//! Mọi việc với iPhone qua cáp. Giữ cùng quy trình với Setup/PhoneLink.swift của bản Mac.

use std::time::Duration;

use idevice::{
    IdeviceError, IdeviceService, RsdService,
    afc::{AfcClient, opcode::AfcFopenMode},
    amfi::AmfiClient,
    core_device_proxy::CoreDeviceProxy,
    dvt::{process_control::ProcessControlClient, remote_server::RemoteServerClient},
    house_arrest::HouseArrestClient,
    installation_proxy::InstallationProxyClient,
    lockdown::LockdownClient,
    provider::UsbmuxdProvider,
    remote_pairing::{RemotePairingLockdownService, RpPairingFile},
    rsd::RsdHandshake,
    usbmuxd::{Connection, UsbmuxdAddr, UsbmuxdConnection},
};

/// Tên máy trong khóa, phải trùng PairingHost trong Shared/PairingHandoff.swift.
const FULL: &str = "Locaway";
const LITE: &str = "LocaWay Lite";
/// Hai tên này phải trùng Shared/PairingHandoff.swift.
const KEY_FILE: &str = "locaway-pairing.plist";
const PAIRED_MARKER: &str = "locaway-paired";

#[derive(Clone, Debug, PartialEq)]
pub enum Trouble {
    NotTrusted,
    TooOld,
    DeveloperModeOff,
    AppMissing,
}

/// Một bản LocaWay trên iPhone. Tìm theo tên tệp chạy chứ không theo mã app, vì mỗi người tự ký có một mã khác nhau.
#[derive(Clone, Debug, PartialEq)]
pub struct InstalledApp {
    pub id: String,
    /// Tên máy phải ghi trong khóa của bản này.
    pub host: &'static str,
}

impl InstalledApp {
    fn host_for(program: &str) -> Option<&'static str> {
        match program {
            // LocationSimu là tên của các bản cũ.
            "LocaWay" | "LocationSimu" => Some(FULL),
            "LocaWayLite" => Some(LITE),
            _ => None,
        }
    }
}

#[derive(Clone, Debug, PartialEq)]
pub struct Phone {
    pub udid: String,
    /// Đổi sau mỗi lần cắm lại.
    pub connection: u32,
    pub name: String,
    pub version: String,
    pub trouble: Option<Trouble>,
    pub app: Option<InstalledApp>,
    /// LocaWay trên máy này đã có khóa.
    pub paired: bool,
}

#[derive(Clone, Debug, PartialEq)]
pub enum Fault {
    /// Không gọi được dịch vụ của Apple trên máy tính, tức là chưa cài iTunes.
    NoAppleService,
    /// Bản LocaWay trên iPhone chưa mở thư mục để nhận khóa.
    OldApp,
    Denied,
    Other(String),
}

impl From<IdeviceError> for Fault {
    fn from(error: IdeviceError) -> Self {
        match error {
            IdeviceError::UserDeniedPairing => Fault::Denied,
            error => Fault::Other(format!("{error} ({})", error.code())),
        }
    }
}

/// iPhone rút giữa chừng có thể không trả lời, nên việc nào cũng có hạn chờ.
pub async fn within<T>(seconds: u64, work: impl Future<Output = Result<T, Fault>>) -> Result<T, Fault> {
    tokio::time::timeout(Duration::from_secs(seconds), work)
        .await
        .unwrap_or_else(|_| Err(Fault::Other("timeout".into())))
}

async fn mux() -> Result<UsbmuxdConnection, Fault> {
    UsbmuxdConnection::default().await.map_err(|error| match error {
        IdeviceError::Socket(_) => Fault::NoAppleService,
        error => error.into(),
    })
}

pub async fn wired() -> Result<Vec<Phone>, Fault> {
    let devices = mux().await?.get_devices().await?;
    Ok(devices
        .into_iter()
        .filter(|device| device.connection_type == Connection::Usb)
        .map(|device| Phone {
            udid: device.udid,
            connection: device.device_id,
            name: "iPhone".into(),
            version: String::new(),
            trouble: None,
            app: None,
            paired: false,
        })
        .collect())
}

pub fn supports(version: &str) -> bool {
    let mut parts = version.split('.').map(|part| part.parse::<u32>().unwrap_or(0));
    (parts.next().unwrap_or(0), parts.next().unwrap_or(0)) >= (17, 4)
}

impl Phone {
    fn provider(&self) -> UsbmuxdProvider {
        UsbmuxdProvider {
            addr: UsbmuxdAddr::default(),
            tag: self.connection,
            udid: self.udid.clone(),
            device_id: self.connection,
            label: "locaway".into(),
        }
    }

    pub async fn inspect(mut self) -> Result<Phone, Fault> {
        let provider = self.provider();
        let mut lockdown = LockdownClient::connect(&provider).await?;
        if let Some(name) = text(&mut lockdown, "DeviceName").await {
            self.name = name;
        }
        self.version = text(&mut lockdown, "ProductVersion").await.unwrap_or_default();
        if !self.version.is_empty() && !supports(&self.version) {
            self.trouble = Some(Trouble::TooOld);
            return Ok(self);
        }
        let trusted = match mux().await?.get_pair_record(&self.udid).await {
            Ok(record) => match lockdown.start_session(&record).await {
                Ok(_) => true,
                // iPhone đã quên máy tính này. Lỗi khác thì không được hỏi Tin cậy lại.
                Err(IdeviceError::InvalidHostID) => false,
                Err(error) => return Err(error.into()),
            },
            Err(error @ IdeviceError::Socket(_)) => return Err(error.into()),
            Err(_) => false,
        };
        if !trusted {
            self.trouble = Some(Trouble::NotTrusted);
            return Ok(self);
        }
        // Không đọc được thì bỏ qua, để không chặn nhầm.
        let developer = lockdown
            .get_value(Some("DeveloperModeStatus"), Some("com.apple.security.mac.amfi"))
            .await
            .ok()
            .and_then(|value| value.as_boolean());
        if developer == Some(false) {
            self.trouble = Some(Trouble::DeveloperModeOff);
        } else {
            let apps = self.installed_apps().await?;
            self.app = apps.first().cloned();
            self.paired = self.app.is_some();
            // Có cả hai bản thì lo bản chưa ghép đôi trước.
            for app in &apps {
                if !self.has_file(app, PAIRED_MARKER).await.unwrap_or(false) {
                    self.app = Some(app.clone());
                    self.paired = false;
                    break;
                }
            }
            if apps.is_empty() {
                self.trouble = Some(Trouble::AppMissing);
            }
        }
        Ok(self)
    }

    /// Làm iPhone hiện câu hỏi Tin cậy rồi chờ người dùng trả lời, khỏi phải mở iTunes.
    pub async fn ask_trust(&self) -> Result<(), Fault> {
        let mut mux = mux().await?;
        let buid = mux.get_buid().await?;
        let host = uuid::Uuid::new_v4().to_string().to_uppercase();
        let mut lockdown = LockdownClient::connect(&self.provider()).await?;
        let mut record = lockdown.pair(host, buid, Some(FULL)).await?;
        record.udid = Some(self.udid.clone());
        Ok(mux.save_pair_record(&self.udid, record.serialize()?).await?)
    }

    /// iPhone chưa từng nối với Xcode không có mục Chế độ nhà phát triển, lệnh này làm mục đó hiện ra.
    pub async fn reveal_developer_mode(&self) -> Result<(), Fault> {
        Ok(AmfiClient::connect(&self.provider()).await?.reveal_developer_mode_option_in_ui().await?)
    }

    /// Tạo khóa rồi đưa thẳng vào LocaWay. Khóa điều khiển được iPhone nên không ghi ra ổ đĩa máy tính.
    pub async fn pair(&self) -> Result<(), Fault> {
        // Mở app trước, để không tạo khóa mới rồi mới biết là không chép được.
        let app = self.app()?;
        let mut files = self.app_files(app).await?;
        let service = RemotePairingLockdownService::connect(&self.provider()).await?;
        let mut key = RpPairingFile::generate(app.host);
        // Qua cáp đã tin cậy thì iPhone không hỏi mã, nên mã này không được dùng tới.
        service.into_client(app.host)?.connect(&mut key, async || "000000".to_string()).await?;

        // Ghi tên tạm rồi mới đổi tên, để LocaWay không đọc phải tệp dở.
        let target = format!("/Documents/{KEY_FILE}");
        let draft = format!("{target}.tmp");
        let mut file = files.open(&draft, AfcFopenMode::WrOnly).await?;
        let written = file.write_entire(&key.to_bytes()).await;
        file.close().await?;
        written?;
        let _ = files.remove(&target).await;
        Ok(files.rename(&draft, &target).await?)
    }

    /// LocaWay xóa tệp ngay khi nhận, nên tệp biến mất nghĩa là app đã có khóa.
    pub async fn took_key(&self) -> Result<bool, Fault> {
        Ok(!self.has_file(self.app()?, KEY_FILE).await?)
    }

    /// Đưa LocaWay lên màn hình để người dùng làm tiếp. Dùng dịch vụ có sẵn trong iOS (đã thấy ở 26.1); máy nào thiếu thì báo lỗi.
    pub async fn open_app(&self) -> Result<(), Fault> {
        let proxy = CoreDeviceProxy::connect(&self.provider()).await?;
        let port = proxy.tunnel_info().server_rsd_port;
        let mut adapter = proxy.create_software_tunnel()?.to_async_handle();
        let mut handshake = RsdHandshake::new(adapter.connect(port).await.map_err(IdeviceError::from)?).await?;
        let mut server = RemoteServerClient::connect_rsd(&mut adapter, &mut handshake).await?;
        server.read_message(0).await?;
        let mut control = ProcessControlClient::new(&mut server).await?;
        // Không tắt app đang chạy, vì có thể đang giả lập vị trí.
        control.launch_app(&self.app()?.id, None, None, false, false).await?;
        Ok(())
    }

    fn app(&self) -> Result<&InstalledApp, Fault> {
        self.app.as_ref().ok_or(Fault::Other("LocaWay?".into()))
    }

    async fn installed_apps(&self) -> Result<Vec<InstalledApp>, Fault> {
        let mut proxy = InstallationProxyClient::connect(&self.provider()).await?;
        let mut apps: Vec<InstalledApp> = proxy
            .get_apps(Some("User"), None)
            .await?
            .into_iter()
            .filter_map(|(id, details)| {
                let program = details.as_dictionary()?.get("CFBundleExecutable")?.as_string()?;
                Some(InstalledApp { id, host: InstalledApp::host_for(program)? })
            })
            .collect();
        apps.sort_by(|a, b| a.id.cmp(&b.id));
        Ok(apps)
    }

    async fn has_file(&self, app: &InstalledApp, name: &str) -> Result<bool, Fault> {
        let names = self.app_files(app).await?.list_dir("/Documents").await?;
        Ok(names.iter().any(|found| found == name))
    }

    async fn app_files(&self, app: &InstalledApp) -> Result<AfcClient, Fault> {
        let house = HouseArrestClient::connect(&self.provider()).await?;
        house.vend_documents(&app.id).await.map_err(|error| match error {
            // Rút cáp giữa chừng không có nghĩa là app cũ.
            IdeviceError::Socket(_) => error.into(),
            _ => Fault::OldApp,
        })
    }
}

async fn text(lockdown: &mut LockdownClient, key: &str) -> Option<String> {
    lockdown.get_value(Some(key), None).await.ok()?.as_string().map(str::to_string)
}

#[cfg(test)]
mod tests {
    use super::{FULL, InstalledApp, LITE, supports};

    #[test]
    fn finds_app_by_program_name() {
        for full in ["LocaWay", "LocationSimu"] {
            assert_eq!(InstalledApp::host_for(full), Some(FULL));
        }
        assert_eq!(InstalledApp::host_for("LocaWayLite"), Some(LITE));
        assert_eq!(InstalledApp::host_for("Other"), None);
    }

    #[test]
    fn checks_ios_version() {
        for old in ["16.7.2", "17", "17.3.1", "", "abc"] {
            assert!(!supports(old), "{old}");
        }
        for new in ["17.4", "17.10", "18.0", "26.1"] {
            assert!(supports(new), "{new}");
        }
    }
}
