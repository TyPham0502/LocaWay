//! Cửa sổ của LocaWay Setup, cùng bố cục với Setup/SetupView.swift của bản Mac.

use std::sync::Arc;

use egui::{Align, Color32, FontData, FontDefinitions, FontFamily, FontId, Layout, RichText, Vec2};

#[cfg(debug_assertions)]
use crate::argument;
use crate::{
    model::{Model, State},
    phone::{Fault, Phone, Trouble},
    text::{self, Language},
};

pub const SIZE: Vec2 = Vec2::new(460.0, 500.0);
const ACCENT: Color32 = Color32::from_rgb(0x5A, 0x46, 0xE0);
const ITUNES: &str = "https://www.apple.com/itunes/download/win64";

pub struct View {
    model: Model,
    language: Language,
    logo: egui::TextureHandle,
}

struct Page {
    title: String,
    message: String,
    steps: Vec<&'static str>,
    footer: Footer,
}

enum Footer {
    Waiting,
    Spinner,
    Itunes,
    Pair(Phone, &'static str),
    Close,
}

pub fn picture(png: &[u8]) -> image::RgbaImage {
    image::load_from_memory(png).expect("ảnh đi kèm app").into_rgba8()
}

impl View {
    pub fn new(context: &egui::Context, language: Language) -> Self {
        context.set_fonts(fonts(language));
        let logo = picture(include_bytes!("../assets/logo.png"));
        let size = [logo.width() as usize, logo.height() as usize];
        let logo = egui::ColorImage::from_rgba_unmultiplied(size, &logo);
        let logo = context.load_texture("logo", logo, egui::TextureOptions::LINEAR);
        // Chữ phụ của egui hơi mờ so với nền.
        context.style_mut_of(egui::Theme::Dark, |style| style.visuals.override_text_color = Some(Color32::from_gray(185)));
        context.style_mut_of(egui::Theme::Light, |style| style.visuals.override_text_color = Some(Color32::from_gray(80)));
        let repaint = context.clone();
        #[cfg(debug_assertions)]
        context.set_theme(theme());
        #[cfg(debug_assertions)]
        if let Some(state) = argument("--demo").and_then(|name| demo(&name)) {
            return Self { model: Model::fixed(state), language, logo };
        }
        let model = Model::start(move || repaint.request_repaint());
        Self { model, language, logo }
    }

    fn page(&self) -> Page {
        let language = self.language;
        let page = |title, message, steps: &[text::Text], footer| Page {
            title: language.text(title).into(),
            message: language.text(message).into(),
            steps: steps.iter().map(|step| language.text(*step)).collect(),
            footer,
        };
        match self.model.state() {
            State::NoAppleService => page(
                text::NO_APPLE_TITLE,
                text::NO_APPLE_TEXT,
                &[text::NO_APPLE_1, text::NO_APPLE_2, text::NO_APPLE_3],
                Footer::Itunes,
            ),
            State::Searching => page(text::SEARCHING_TITLE, text::SEARCHING_TEXT, &[], Footer::Waiting),
            State::Several => page(text::SEVERAL_TITLE, text::SEVERAL_TEXT, &[], Footer::Waiting),
            State::Blocked(phone) => match phone.trouble {
                Some(Trouble::TooOld) => Page {
                    message: language.fill(text::OLD_IOS_TEXT, &phone.version),
                    ..page(text::OLD_IOS_TITLE, text::OLD_IOS_TEXT, &[], Footer::Waiting)
                },
                Some(Trouble::DeveloperModeOff) => page(
                    text::DEVELOPER_TITLE,
                    text::DEVELOPER_TEXT,
                    &[text::DEVELOPER_1, text::DEVELOPER_2, text::DEVELOPER_3],
                    Footer::Waiting,
                ),
                Some(Trouble::AppMissing) => page(text::MISSING_TITLE, text::MISSING_TEXT, &[], Footer::Waiting),
                Some(Trouble::NotTrusted) | None => page(
                    text::TRUST_TITLE,
                    text::TRUST_TEXT,
                    &[text::TRUST_1, text::TRUST_2, text::TRUST_3],
                    Footer::Waiting,
                ),
            },
            State::Paired(phone) => Page {
                title: language.fill(text::PAIRED_TITLE, &phone.name),
                footer: Footer::Pair(phone, language.text(text::PAIR_AGAIN)),
                ..page(text::PAIRED_TITLE, text::PAIRED_TEXT, &[], Footer::Spinner)
            },
            State::Pairing(_) => page(text::PAIRING_TITLE, text::PAIRING_TEXT, &[], Footer::Spinner),
            State::Sent(_) => page(text::SENT_TITLE, text::SENT_TEXT, &[], Footer::Waiting),
            State::Finished(_) => page(text::FINISHED_TITLE, text::FINISHED_TEXT, &[], Footer::Close),
            State::Failed(phone, fault) => Page {
                message: match fault {
                    Fault::OldApp => language.text(text::OLD_APP).into(),
                    Fault::Other(detail) => language.fill(text::FAILED_TEXT, &detail),
                    fault => language.fill(text::FAILED_TEXT, &format!("{fault:?}")),
                },
                footer: match phone {
                    Some(phone) => Footer::Pair(phone, language.text(text::RETRY)),
                    None => Footer::Spinner,
                },
                ..page(text::FAILED_TITLE, text::FAILED_TEXT, &[], Footer::Spinner)
            },
        }
    }
}

impl eframe::App for View {
    fn ui(&mut self, ui: &mut egui::Ui, _: &mut eframe::Frame) {
        #[cfg(debug_assertions)]
        snapshot(ui.ctx());
        let page = self.page();
        let strong = if ui.visuals().dark_mode { Color32::WHITE } else { Color32::from_gray(20) };
        let card = if ui.visuals().dark_mode { Color32::from_gray(44) } else { Color32::from_gray(236) };
        let frame = egui::Frame::central_panel(ui.style()).inner_margin(28.0);
        egui::CentralPanel::default().frame(frame).show(ui, |ui| {
            ui.with_layout(Layout::bottom_up(Align::Center), |ui| {
                ui.allocate_ui_with_layout(Vec2::new(ui.available_width(), 36.0), Layout::top_down(Align::Center), |ui| {
                    self.footer(ui, page.footer);
                });
                ui.with_layout(Layout::top_down(Align::Center), |ui| {
                    ui.add_space(8.0);
                    ui.add(egui::Image::new(&self.logo).fit_to_exact_size(Vec2::splat(76.0)).corner_radius(17.0));
                    ui.add_space(18.0);
                    ui.label(RichText::new(page.title).font(bold(21.0)).color(strong));
                    ui.add_space(6.0);
                    ui.label(RichText::new(page.message).size(15.0));
                    if page.steps.is_empty() {
                        return;
                    }
                    ui.add_space(18.0);
                    egui::Frame::new().fill(card).corner_radius(14.0).inner_margin(16.0).show(ui, |ui| {
                        ui.set_width(ui.available_width());
                        ui.spacing_mut().item_spacing.y = 10.0;
                        for (index, step) in page.steps.iter().enumerate() {
                            ui.with_layout(Layout::left_to_right(Align::Min), |ui| {
                                let (circle, _) = ui.allocate_exact_size(Vec2::splat(22.0), egui::Sense::hover());
                                ui.painter().circle_filled(circle.center(), 11.0, ACCENT);
                                ui.painter().text(
                                    circle.center(),
                                    egui::Align2::CENTER_CENTER,
                                    index + 1,
                                    bold(12.0),
                                    Color32::WHITE,
                                );
                                ui.add_space(4.0);
                                // Dòng đầu ngang tâm với số thứ tự.
                                ui.vertical(|ui| {
                                    ui.add_space(2.0);
                                    ui.add(egui::Label::new(RichText::new(*step).size(15.0).color(strong)).wrap());
                                });
                            });
                        }
                    });
                });
            });
        });
    }
}

impl View {
    fn footer(&self, ui: &mut egui::Ui, footer: Footer) {
        let button = |ui: &mut egui::Ui, title: &str| {
            let title = RichText::new(title).font(bold(15.0)).color(Color32::WHITE);
            ui.add(egui::Button::new(title).fill(ACCENT).corner_radius(8.0).min_size(Vec2::new(170.0, 36.0))).clicked()
        };
        let spinner = |size| egui::Spinner::new().size(size).color(ui.visuals().text_color());
        let (small, large) = (spinner(16.0), spinner(22.0));
        match footer {
            Footer::Waiting => {
                ui.horizontal(|ui| {
                    let label = self.language.text(text::WAITING);
                    // Tự căn giữa cả vòng quay lẫn chữ.
                    let width = ui.painter().layout_no_wrap(label.into(), FontId::proportional(14.0), Color32::WHITE).size().x + 26.0;
                    ui.add_space(((ui.available_width() - width) / 2.0).max(0.0));
                    ui.add(small);
                    ui.label(RichText::new(label).size(14.0));
                });
            }
            Footer::Spinner => {
                ui.add(large);
            }
            Footer::Itunes => {
                if button(ui, self.language.text(text::GET_ITUNES)) {
                    open(ITUNES);
                }
            }
            Footer::Pair(phone, title) => {
                if button(ui, title) {
                    self.model.pair(phone);
                }
            }
            Footer::Close => {
                if button(ui, self.language.text(text::CLOSE)) {
                    ui.ctx().send_viewport_cmd(egui::ViewportCommand::Close);
                }
            }
        }
    }
}

fn bold(size: f32) -> FontId {
    FontId::new(size, FontFamily::Name("bold".into()))
}

fn open(link: &str) {
    let program = if cfg!(windows) { "explorer" } else { "open" };
    let _ = std::process::Command::new(program).arg(link).spawn();
}

/// Phông có sẵn của egui thiếu dấu tiếng Việt và chữ Trung, Nhật, Hàn, nên dùng phông của hệ điều hành.
fn fonts(language: Language) -> FontDefinitions {
    #[cfg(windows)]
    let (folder, latin, chinese, japanese, korean) = (
        std::env::var("WINDIR").unwrap_or_else(|_| r"C:\Windows".into()) + r"\Fonts\",
        ["segoeui.ttf", "seguisb.ttf"],
        ["msyh.ttc", "msyhbd.ttc"],
        ["YuGothM.ttc", "YuGothB.ttc"],
        ["malgun.ttf", "malgunbd.ttf"],
    );
    #[cfg(not(windows))]
    let (folder, latin, chinese, japanese, korean) = (
        "/System/Library/Fonts/".to_string(),
        ["Supplemental/Arial.ttf", "Supplemental/Arial Bold.ttf"],
        ["Hiragino Sans GB.ttc", "Hiragino Sans GB.ttc"],
        ["ヒラギノ角ゴシック W3.ttc", "ヒラギノ角ゴシック W6.ttc"],
        ["AppleSDGothicNeo.ttc", "AppleSDGothicNeo.ttc"],
    );
    let mut files = vec![latin, chinese, japanese, korean];
    // Chữ Hán của ba tiếng dùng chung mã nhưng khác nét, nên phông của tiếng đang dùng phải đứng trước.
    match language {
        Language::Japanese => files.swap(1, 2),
        Language::Korean => files.swap(1, 3),
        _ => {}
    }
    let mut fonts = FontDefinitions::default();
    for (weight, family) in [FontFamily::Proportional, FontFamily::Name("bold".into())].into_iter().enumerate() {
        let mut names = Vec::new();
        for file in &files {
            let Ok(bytes) = std::fs::read(format!("{folder}{}", file[weight])) else { continue };
            let name = format!("{}-{weight}", file[weight]);
            fonts.font_data.insert(name.clone(), Arc::new(FontData::from_owned(bytes)));
            names.push(name);
        }
        // Phông đi kèm vẫn đứng cuối, để thiếu phông hệ thống cũng còn chữ.
        names.extend(fonts.families.get(&FontFamily::Proportional).cloned().unwrap_or_default());
        fonts.families.insert(family, names);
    }
    fonts
}

#[cfg(debug_assertions)]
fn demo(name: &str) -> Option<State> {
    let phone = |trouble| Phone {
        udid: "demo".into(),
        connection: 0,
        name: "iPhone".into(),
        version: "16.7".into(),
        trouble,
        app: None,
        paired: false,
    };
    Some(match name {
        "itunes" => State::NoAppleService,
        "searching" => State::Searching,
        "several" => State::Several,
        "trust" => State::Blocked(phone(Some(Trouble::NotTrusted))),
        "old" => State::Blocked(phone(Some(Trouble::TooOld))),
        "off" => State::Blocked(phone(Some(Trouble::DeveloperModeOff))),
        "missing" => State::Blocked(phone(Some(Trouble::AppMissing))),
        "paired" => State::Paired(phone(None)),
        "pairing" => State::Pairing(phone(None)),
        "sent" => State::Sent(phone(None)),
        "finished" => State::Finished(phone(None)),
        "failed" => State::Failed(Some(phone(None)), Fault::Other("demo (1)".into())),
        _ => return None,
    })
}

#[cfg(debug_assertions)]
fn theme() -> egui::ThemePreference {
    match argument("--theme").as_deref() {
        Some("light") => egui::ThemePreference::Light,
        Some("dark") => egui::ThemePreference::Dark,
        _ => egui::ThemePreference::System,
    }
}

/// Lưu ảnh cửa sổ rồi đóng, để kiểm tra giao diện.
#[cfg(debug_assertions)]
fn snapshot(context: &egui::Context) {
    let Some(path) = argument("--snapshot") else { return };
    if context.cumulative_frame_nr() == 10 {
        let window = context.clone();
        context.request_screenshot(move |image| {
            let [width, height] = image.resolution();
            let bytes = image.pixels().iter().flat_map(|pixel| pixel.to_array()).collect();
            let _ = image::RgbaImage::from_raw(width as u32, height as u32, bytes).map(|image| image.save(path));
            window.send_viewport_cmd(egui::ViewportCommand::Close);
        });
    }
    context.request_repaint();
}
