//! Theo dõi iPhone và quyết định màn hình đang hiện. Tương ứng Setup/SetupModel.swift của bản Mac.

use std::{
    sync::{Arc, Mutex},
    time::Duration,
};

use tokio::sync::mpsc::{UnboundedReceiver, UnboundedSender, unbounded_channel};

use crate::log;
use crate::phone::{self, Fault, Phone, Trouble, within};

#[derive(Clone, Debug, PartialEq)]
pub enum State {
    /// Máy tính chưa có phần mềm của Apple.
    NoAppleService,
    Searching,
    Several,
    Blocked(Phone),
    Paired(Phone),
    Pairing(Phone),
    Sent(Phone),
    Finished(Phone),
    Failed(Option<Phone>, Fault),
}

pub struct Model {
    state: Arc<Mutex<State>>,
    pair: UnboundedSender<Phone>,
}

impl Model {
    pub fn start(repaint: impl Fn() + Send + 'static) -> Self {
        let state = Arc::new(Mutex::new(State::Searching));
        let (pair, requests) = unbounded_channel();
        let mut watcher = Watcher { state: state.clone(), repaint: Box::new(repaint), revealed: None, denied: None, opened: None };
        std::thread::spawn(move || {
            tokio::runtime::Builder::new_current_thread()
                .enable_all()
                .build()
                .expect("tokio")
                .block_on(watcher.run(requests))
        });
        Self { state, pair }
    }

    /// Chỉ để xem từng màn hình, không theo dõi iPhone.
    #[cfg(debug_assertions)]
    pub fn fixed(state: State) -> Self {
        Self { state: Arc::new(Mutex::new(state)), pair: unbounded_channel().0 }
    }

    pub fn state(&self) -> State {
        self.state.lock().unwrap().clone()
    }

    pub fn pair(&self, phone: Phone) {
        let _ = self.pair.send(phone);
    }
}

struct Watcher {
    state: Arc<Mutex<State>>,
    repaint: Box<dyn Fn() + Send>,
    /// Lần cắm đã được làm hiện mục Chế độ nhà phát triển.
    revealed: Option<u32>,
    /// Lần cắm mà người dùng đã chọn Không tin cậy: iPhone không hỏi lại tới khi cắm lại.
    denied: Option<u32>,
    /// Lần mở LocaWay gần nhất; lỗi thì thử lại, vì iPhone đang khóa màn hình không cho mở app.
    opened: Option<Result<(), Fault>>,
}

impl Watcher {
    async fn run(&mut self, mut requests: UnboundedReceiver<Phone>) {
        log::write("Searching");
        // Thử ghép lại mà không cần bấm nút: "--repair yes".
        #[cfg(debug_assertions)]
        if crate::argument("--repair").is_some()
            && let State::Paired(phone) = self.look().await
        {
            self.pair(phone).await;
        }
        loop {
            self.refresh().await;
            tokio::select! {
                request = requests.recv() => match request {
                    Some(phone) => {
                        self.pair(phone).await;
                        // Bấm nhiều lần trong lúc đang ghép thì chỉ tính một.
                        while requests.try_recv().is_ok() {}
                    }
                    None => return,
                },
                _ = tokio::time::sleep(Duration::from_secs(2)) => {}
            }
        }
    }

    fn show(&self, next: State) {
        let mut state = self.state.lock().unwrap();
        if *state != next {
            log::write(&describe(&next));
            *state = next;
            (self.repaint)();
        }
    }

    async fn refresh(&mut self) {
        let current = self.state.lock().unwrap().clone();
        if let State::Sent(phone) | State::Finished(phone) | State::Failed(Some(phone), _) = &current {
            // Giữ kết quả trên màn hình tới khi rút cáp.
            let plugged = match within(10, phone::wired()).await {
                Ok(phones) => phones.iter().any(|other| other.udid == phone.udid),
                Err(_) => true,
            };
            if plugged {
                if matches!(current, State::Sent(_)) {
                    if within(10, phone.took_key()).await == Ok(true) {
                        self.show(State::Finished(phone.clone()));
                    } else if self.opened != Some(Ok(())) {
                        self.open(phone).await;
                    }
                }
                return;
            }
        }
        match self.look().await {
            State::Pairing(phone) => self.pair(phone).await,
            State::Blocked(phone) => {
                self.show(State::Blocked(phone.clone()));
                self.help(phone).await;
            }
            next => self.show(next),
        }
    }

    async fn look(&self) -> State {
        let mut phones = match within(10, phone::wired()).await {
            Ok(phones) => phones,
            Err(Fault::NoAppleService) => return State::NoAppleService,
            Err(fault) => return State::Failed(None, fault),
        };
        let phone = match phones.len() {
            0 => return State::Searching,
            1 => phones.remove(0),
            _ => return State::Several,
        };
        match within(20, phone.inspect()).await {
            Ok(phone) if phone.trouble.is_some() => State::Blocked(phone),
            // Cắm cáp là ghép luôn; máy đã ghép thì chỉ ghép lại khi người dùng bấm.
            Ok(phone) if phone.paired => State::Paired(phone),
            Ok(phone) => State::Pairing(phone),
            Err(Fault::NoAppleService) => State::NoAppleService,
            Err(fault) => State::Failed(None, fault),
        }
    }

    /// Những việc làm thay người dùng được khi iPhone chưa sẵn sàng.
    async fn help(&mut self, phone: Phone) {
        match phone.trouble {
            Some(Trouble::NotTrusted) if self.denied != Some(phone.connection) => {
                // iPhone đang khóa cũng báo lỗi ở đây; vòng sau sẽ hỏi lại.
                let answer = within(120, phone.ask_trust()).await;
                log::write(&format!("hỏi Tin cậy: {answer:?}"));
                if answer == Err(Fault::Denied) {
                    self.denied = Some(phone.connection);
                }
            }
            Some(Trouble::DeveloperModeOff) if self.revealed != Some(phone.connection) => {
                let answer = within(10, phone.reveal_developer_mode()).await;
                log::write(&format!("hiện mục Chế độ nhà phát triển: {answer:?}"));
                if answer.is_ok() {
                    self.revealed = Some(phone.connection);
                }
            }
            _ => {}
        }
    }

    async fn pair(&mut self, phone: Phone) {
        self.show(State::Pairing(phone.clone()));
        if let Err(fault) = within(60, phone.pair()).await {
            return self.show(State::Failed(Some(phone), fault));
        }
        self.show(State::Sent(phone.clone()));
        self.opened = None;
        self.open(&phone).await;
    }

    /// Không mở được thì màn hình đang nhắc người dùng tự mở.
    async fn open(&mut self, phone: &Phone) {
        // Giả lỗi ở lần đầu để xem có tự thử lại không: "--failopen yes".
        #[cfg(debug_assertions)]
        if self.opened.is_none() && crate::argument("--failopen").is_some() {
            log::write("mở LocaWay: lỗi giả");
            self.opened = Some(Err(Fault::Other("failopen".into())));
            return;
        }
        let opened = Some(within(20, phone.open_app()).await);
        // Cùng một lỗi lặp lại thì chỉ ghi một lần.
        if self.opened != opened {
            log::write(&format!("mở LocaWay: {opened:?}"));
            self.opened = opened;
        }
    }
}

/// Không in tên hay mã máy ra nhật ký.
fn describe(state: &State) -> String {
    match state {
        State::Blocked(phone) => format!("Blocked {:?}", phone.trouble),
        State::Failed(_, fault) => format!("Failed {fault:?}"),
        state => format!("{state:?}").split('(').next().unwrap_or_default().to_string(),
    }
}
