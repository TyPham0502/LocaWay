//! Câu chữ của cửa sổ, theo thứ tự: Việt, Anh, Trung giản thể, Nhật, Hàn. Phần giống bản Mac lấy từ Setup/Localizable.xcstrings.

#[derive(Clone, Copy, Debug, PartialEq)]
pub enum Language {
    Vietnamese,
    English,
    Chinese,
    Japanese,
    Korean,
}

impl Language {
    /// "vi-VN" thành tiếng Việt; tiếng chưa có thì dùng tiếng Anh.
    pub fn from_tag(tag: &str) -> Self {
        match tag.split(['-', '_']).next().unwrap_or_default() {
            "vi" => Self::Vietnamese,
            "zh" => Self::Chinese,
            "ja" => Self::Japanese,
            "ko" => Self::Korean,
            _ => Self::English,
        }
    }

    pub fn text(self, text: Text) -> &'static str {
        text[self as usize]
    }

    /// Điền một giá trị vào chỗ `{}`.
    pub fn fill(self, text: Text, value: &str) -> String {
        self.text(text).replace("{}", value)
    }
}

pub type Text = [&'static str; 5];

pub const WAITING: Text = [
    "Đang chờ, xong sẽ tự chuyển bước.",
    "Waiting. The next step appears automatically.",
    "正在等待，完成后会自动进入下一步。",
    "待機中です。完了すると自動で次に進みます。",
    "대기 중입니다. 완료되면 자동으로 다음 단계로 넘어갑니다.",
];
pub const RETRY: Text = [
    "Thử lại",
    "Try Again",
    "重试",
    "再試行",
    "다시 시도",
];
pub const CLOSE: Text = [
    "Đóng",
    "Close",
    "关闭",
    "閉じる",
    "닫기",
];
pub const PAIR_AGAIN: Text = [
    "Ghép đôi lại",
    "Pair Again",
    "重新配对",
    "再ペアリング",
    "다시 페어링",
];
pub const GET_ITUNES: Text = [
    "Tải iTunes",
    "Get iTunes",
    "下载 iTunes",
    "iTunesを入手",
    "iTunes 다운로드",
];
pub const NO_APPLE_TITLE: Text = [
    "Máy tính cần có iTunes",
    "This PC Needs iTunes",
    "这台电脑需要 iTunes",
    "このPCにはiTunesが必要です",
    "이 PC에 iTunes가 필요합니다",
];
pub const NO_APPLE_TEXT: Text = [
    "Windows cần phần mềm này của Apple để nhận iPhone.",
    "Windows needs this Apple software to recognize an iPhone.",
    "Windows 需要 Apple 的这款软件才能识别 iPhone。",
    "WindowsがiPhoneを認識するには、Appleのこのソフトウェアが必要です。",
    "Windows에서 iPhone을 인식하려면 Apple의 이 소프트웨어가 필요합니다.",
];
pub const NO_APPLE_1: Text = [
    "Bấm Tải iTunes, tải xong thì mở tệp để cài.",
    "Click Get iTunes, then open the downloaded file to install it.",
    "点击“下载 iTunes”，下载完成后打开文件进行安装。",
    "「iTunesを入手」をクリックし、ダウンロードしたファイルを開いてインストールします。",
    "‘iTunes 다운로드’를 클릭한 다음 다운로드한 파일을 열어 설치하세요.",
];
pub const NO_APPLE_2: Text = [
    "Mở iTunes một lần.",
    "Open iTunes once.",
    "打开一次 iTunes。",
    "iTunesを一度開きます。",
    "iTunes를 한 번 여세요.",
];
pub const NO_APPLE_3: Text = [
    "Quay lại đây. Nếu vẫn thấy trang này, hãy khởi động lại máy tính.",
    "Come back here. If this page is still showing, restart the PC.",
    "返回此处。如果仍显示此页面，请重新启动电脑。",
    "ここに戻ります。この画面が消えない場合は、PCを再起動してください。",
    "여기로 돌아오세요. 이 화면이 계속 보이면 PC를 재시동하세요.",
];
pub const SEARCHING_TITLE: Text = [
    "Cắm iPhone vào máy tính",
    "Connect Your iPhone to the PC",
    "将 iPhone 连接到电脑",
    "iPhoneをPCに接続",
    "iPhone을 PC에 연결하세요",
];
pub const SEARCHING_TEXT: Text = [
    "Dùng cáp truyền được dữ liệu và mở khóa iPhone.",
    "Use a cable that carries data, and unlock the iPhone.",
    "请使用可传输数据的线缆，并解锁 iPhone。",
    "データ通信に対応したケーブルを使い、iPhoneのロックを解除してください。",
    "데이터 전송이 가능한 케이블을 사용하고 iPhone의 잠금을 해제하세요.",
];
pub const SEVERAL_TITLE: Text = [
    "Chỉ cắm một iPhone",
    "Connect Only One iPhone",
    "请只连接一部 iPhone",
    "iPhoneは1台だけ接続してください",
    "iPhone을 한 대만 연결하세요",
];
pub const SEVERAL_TEXT: Text = [
    "Hãy rút bớt, để lại iPhone muốn dùng LocaWay.",
    "Unplug the others and keep the iPhone you want to use with LocaWay.",
    "请拔掉其他设备，只保留要使用 LocaWay 的 iPhone。",
    "LocaWayを使うiPhoneだけを残し、ほかは取り外してください。",
    "LocaWay를 사용할 iPhone만 남기고 나머지는 분리하세요.",
];
pub const TRUST_TITLE: Text = [
    "Cho iPhone tin cậy máy tính này",
    "Trust This PC on Your iPhone",
    "让 iPhone 信任这台电脑",
    "iPhoneでこのPCを信頼",
    "iPhone에서 이 PC를 신뢰하세요",
];
pub const TRUST_TEXT: Text = [
    "Bước này chỉ cần làm một lần với mỗi máy tính.",
    "You only need to do this once per PC.",
    "每台电脑只需执行一次。",
    "この手順はPCごとに1回だけ必要です。",
    "이 단계는 PC마다 한 번만 하면 됩니다.",
];
pub const TRUST_1: Text = [
    "Mở khóa iPhone.",
    "Unlock the iPhone.",
    "解锁 iPhone。",
    "iPhoneのロックを解除します。",
    "iPhone의 잠금을 해제하세요.",
];
pub const TRUST_2: Text = [
    "Khi iPhone hỏi, chọn Tin cậy và nhập mật mã.",
    "When the iPhone asks, tap Trust and enter your passcode.",
    "iPhone 询问时，轻点“信任”并输入密码。",
    "iPhoneに確認が表示されたら「信頼」をタップし、パスコードを入力します。",
    "iPhone에서 물으면 ‘신뢰’를 탭하고 암호를 입력하세요.",
];
pub const TRUST_3: Text = [
    "Nếu iPhone không hỏi, rút cáp rồi cắm lại.",
    "If it doesn’t ask, unplug the cable and plug it back in.",
    "如果未询问，请拔下线缆后重新连接。",
    "表示されない場合は、ケーブルを抜いて接続し直してください。",
    "묻지 않으면 케이블을 분리했다가 다시 연결하세요.",
];
pub const OLD_IOS_TITLE: Text = [
    "iPhone cần cập nhật",
    "iPhone Needs an Update",
    "iPhone 需要更新",
    "iPhoneのアップデートが必要です",
    "iPhone 업데이트 필요",
];
pub const OLD_IOS_TEXT: Text = [
    "iPhone đang chạy iOS {}. LocaWay cần iOS 17.4 trở lên.",
    "This iPhone runs iOS {}. LocaWay needs iOS 17.4 or later.",
    "此 iPhone 运行 iOS {}。LocaWay 需要 iOS 17.4 或更高版本。",
    "このiPhoneはiOS {}です。LocaWayにはiOS 17.4以降が必要です。",
    "이 iPhone은 iOS {}을(를) 실행 중입니다. LocaWay는 iOS 17.4 이상이 필요합니다.",
];
pub const DEVELOPER_TITLE: Text = [
    "Bật Chế độ nhà phát triển",
    "Turn On Developer Mode",
    "打开开发者模式",
    "デベロッパモードをオンにする",
    "개발자 모드 켜기",
];
pub const DEVELOPER_TEXT: Text = [
    "iOS yêu cầu bật mục này thì LocaWay mới đổi được vị trí.",
    "iOS requires this before LocaWay can change the location.",
    "iOS 要求先打开此选项，LocaWay 才能更改位置。",
    "LocaWayが位置を変更するには、iOSでこの設定が必要です。",
    "LocaWay가 위치를 변경하려면 iOS에서 이 항목을 켜야 합니다.",
];
pub const DEVELOPER_1: Text = [
    "Trên iPhone, mở Cài đặt > Quyền riêng tư & Bảo mật > Chế độ nhà phát triển.",
    "On the iPhone, open Settings > Privacy & Security > Developer Mode.",
    "在 iPhone 上打开“设置”>“隐私与安全性”>“开发者模式”。",
    "iPhoneで「設定」>「プライバシーとセキュリティ」>「デベロッパモード」を開きます。",
    "iPhone에서 설정 > 개인정보 보호 및 보안 > 개발자 모드를 여세요.",
];
pub const DEVELOPER_2: Text = [
    "Bật lên rồi khởi động lại iPhone khi được hỏi.",
    "Turn it on, then restart the iPhone when asked.",
    "打开后，按提示重新启动 iPhone。",
    "オンにして、表示されたらiPhoneを再起動します。",
    "켠 다음 요청이 나타나면 iPhone을 재시동하세요.",
];
pub const DEVELOPER_3: Text = [
    "Mở khóa iPhone và xác nhận bật.",
    "Unlock the iPhone and confirm.",
    "解锁 iPhone 并确认打开。",
    "iPhoneのロックを解除し、オンにすることを確認します。",
    "iPhone의 잠금을 해제하고 켜기를 확인하세요.",
];
pub const MISSING_TITLE: Text = [
    "iPhone chưa có LocaWay",
    "LocaWay Isn’t on This iPhone",
    "iPhone 上没有 LocaWay",
    "iPhoneにLocaWayがありません",
    "iPhone에 LocaWay가 없습니다",
];
pub const MISSING_TEXT: Text = [
    "Hãy cài LocaWay trên iPhone rồi quay lại đây.",
    "Install LocaWay on the iPhone, then come back here.",
    "请在 iPhone 上安装 LocaWay，然后返回此处。",
    "iPhoneにLocaWayをインストールしてから、ここに戻ってください。",
    "iPhone에 LocaWay를 설치한 후 여기로 돌아오세요.",
];
pub const PAIRED_TITLE: Text = [
    "{} đã ghép đôi rồi",
    "{} Is Already Paired",
    "{} 已配对",
    "{}はペアリング済みです",
    "{}은(는) 이미 페어링됨",
];
pub const PAIRED_TEXT: Text = [
    "Bạn chỉ cần mở LocaWay trên iPhone. Hãy ghép lại nếu bạn vừa đổi mật mã iPhone hoặc LocaWay báo cần ghép đôi lại.",
    "Just open LocaWay on the iPhone. Pair again if you changed the iPhone passcode or LocaWay asks you to pair again.",
    "只需在 iPhone 上打开 LocaWay。如果更改过 iPhone 密码，或 LocaWay 提示重新配对，请重新配对。",
    "iPhoneでLocaWayを開くだけです。パスコードを変更した場合や、LocaWayに再ペアリングを求められた場合は、もう一度ペアリングしてください。",
    "iPhone에서 LocaWay를 열기만 하면 됩니다. iPhone 암호를 변경했거나 LocaWay가 다시 페어링하라고 하면 다시 페어링하세요.",
];
pub const PAIRING_TITLE: Text = [
    "Đang ghép đôi…",
    "Pairing…",
    "正在配对…",
    "ペアリング中…",
    "페어링 중…",
];
pub const PAIRING_TEXT: Text = [
    "Giữ iPhone mở khóa và đừng rút cáp.",
    "Keep the iPhone unlocked and don’t unplug the cable.",
    "请保持 iPhone 解锁，不要拔掉线缆。",
    "iPhoneのロックを解除したまま、ケーブルを抜かないでください。",
    "iPhone의 잠금을 해제한 상태로 두고 케이블을 분리하지 마세요.",
];
pub const SENT_TITLE: Text = [
    "Mở LocaWay trên iPhone",
    "Open LocaWay on Your iPhone",
    "在 iPhone 上打开 LocaWay",
    "iPhoneでLocaWayを開く",
    "iPhone에서 LocaWay를 여세요",
];
pub const SENT_TEXT: Text = [
    "LocaWay sẽ nhận khóa ghép đôi ngay khi được mở.",
    "LocaWay picks up the pairing key as soon as it opens.",
    "LocaWay 打开后会立即接收配对密钥。",
    "LocaWayを開くとすぐにペアリングキーを受け取ります。",
    "LocaWay를 열면 바로 페어링 키를 받습니다.",
];
pub const FINISHED_TITLE: Text = [
    "Đã ghép đôi xong",
    "Pairing Complete",
    "配对完成",
    "ペアリング完了",
    "페어링 완료",
];
pub const FINISHED_TEXT: Text = [
    "Bạn rút cáp được rồi. Làm tiếp các bước còn lại trên iPhone.",
    "You can unplug the cable. Finish the remaining steps on the iPhone.",
    "可以拔掉线缆了。请在 iPhone 上完成其余步骤。",
    "ケーブルを抜いてもかまいません。残りの手順をiPhoneで完了してください。",
    "이제 케이블을 분리해도 됩니다. iPhone에서 나머지 단계를 완료하세요.",
];
pub const FAILED_TITLE: Text = [
    "Chưa ghép đôi được",
    "Couldn’t Pair",
    "无法配对",
    "ペアリングできませんでした",
    "페어링하지 못했습니다",
];
pub const FAILED_TEXT: Text = [
    "Hãy mở khóa iPhone, kiểm tra cáp rồi thử lại.\n{}",
    "Unlock the iPhone, check the cable, and try again.\n{}",
    "请解锁 iPhone，检查线缆后重试。\n{}",
    "iPhoneのロックを解除し、ケーブルを確認してから再試行してください。\n{}",
    "iPhone의 잠금을 해제하고 케이블을 확인한 후 다시 시도하세요.\n{}",
];
pub const OLD_APP: Text = [
    "Bản LocaWay trên iPhone đã cũ. Hãy cập nhật app rồi thử lại.",
    "LocaWay on this iPhone is out of date. Update it and try again.",
    "iPhone 上的 LocaWay 版本过旧。请更新后重试。",
    "iPhoneのLocaWayが古いバージョンです。アップデートしてから再試行してください。",
    "iPhone의 LocaWay가 이전 버전입니다. 업데이트한 후 다시 시도하세요.",
];
pub const NO_GRAPHICS: Text = [
    "Máy tính này không mở được cửa sổ LocaWay Setup. Hãy cập nhật trình điều khiển màn hình rồi thử lại.",
    "This PC couldn’t open the LocaWay Setup window. Update the graphics driver and try again.",
    "这台电脑无法打开 LocaWay Setup 窗口。请更新显卡驱动程序后重试。",
    "このPCではLocaWay Setupのウインドウを開けませんでした。グラフィックドライバを更新してから再試行してください。",
    "이 PC에서 LocaWay Setup 창을 열 수 없습니다. 그래픽 드라이버를 업데이트한 후 다시 시도하세요.",
];

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn picks_language() {
        assert_eq!(Language::from_tag("vi-VN"), Language::Vietnamese);
        assert_eq!(Language::from_tag("zh-Hans-CN"), Language::Chinese);
        assert_eq!(Language::from_tag("fr-FR"), Language::English);
        assert_eq!(Language::Korean.fill(PAIRED_TITLE, "A"), "A은(는) 이미 페어링됨");
    }
}
