//! Nhật ký của lần chạy gần nhất, ở thư mục tạm của máy tính (gõ %TEMP% trong File Explorer). Không ghi tên máy, mã máy hay khóa.

use std::{fs, io::Write, path::PathBuf};

fn path() -> PathBuf {
    std::env::temp_dir().join("locaway-setup.log")
}

pub fn start() {
    let _ = fs::write(path(), format!("LocaWay Setup {}\n", env!("CARGO_PKG_VERSION")));
    // Bản phát hành không có cửa sổ dòng lệnh, nên lỗi làm app tắt phải ghi vào đây.
    std::panic::set_hook(Box::new(|panic| write(&panic.to_string())));
}

pub fn write(line: &str) {
    #[cfg(debug_assertions)]
    println!("{line}");
    if let Ok(mut file) = fs::OpenOptions::new().append(true).open(path()) {
        let _ = writeln!(file, "{line}");
    }
}
