#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

mod log;
mod model;
mod phone;
mod text;
mod view;

use text::Language;

fn main() {
    log::start();
    let tag = argument("--lang").or_else(sys_locale::get_locale).unwrap_or_default();
    let language = Language::from_tag(&tag);
    let icon = view::picture(include_bytes!("../assets/logo.png"));
    let options = eframe::NativeOptions {
        viewport: egui::ViewportBuilder::default()
            .with_inner_size(view::SIZE)
            .with_resizable(false)
            .with_maximize_button(false)
            .with_icon(egui::IconData { rgba: icon.to_vec(), width: icon.width(), height: icon.height() }),
        centered: true,
        ..Default::default()
    };
    let opened = eframe::run_native(
        "LocaWay Setup",
        options,
        Box::new(move |context| Ok(Box::new(view::View::new(&context.egui_ctx, language)))),
    );
    if let Err(error) = opened {
        log::write(&format!("không mở được cửa sổ: {error}"));
        alert(&format!("{}\n\n{error}", language.text(text::NO_GRAPHICS)));
    }
}

/// Dùng khi thử: "--lang ja", "--demo trust", "--snapshot anh.png".
#[cfg(debug_assertions)]
fn argument(name: &str) -> Option<String> {
    std::env::args().skip_while(|argument| argument != name).nth(1)
}

#[cfg(not(debug_assertions))]
fn argument(_: &str) -> Option<String> {
    None
}

#[cfg(windows)]
fn alert(message: &str) {
    use windows_sys::Win32::UI::WindowsAndMessaging::{MB_ICONERROR, MessageBoxW};
    let wide = |text: &str| text.encode_utf16().chain([0]).collect::<Vec<u16>>();
    let (message, title) = (wide(message), wide("LocaWay Setup"));
    // An toàn: hai chuỗi đều kết thúc bằng 0 và còn sống tới khi hộp thoại đóng.
    unsafe { MessageBoxW(std::ptr::null_mut(), message.as_ptr(), title.as_ptr(), MB_ICONERROR) };
}

#[cfg(not(windows))]
fn alert(message: &str) {
    eprintln!("{message}");
}
