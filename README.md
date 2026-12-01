# Nghe Kinh – iOS

Bản iOS (SwiftUI) của Nghe Kinh, chuyển từ bản Android
([Tuancoder128/NgheKinh](https://github.com/Tuancoder128/NgheKinh)).

> **Đã viết đủ các màn hình nhưng chưa build thử:** mã được viết trên Windows, chưa qua trình biên dịch Swift. Lần đầu
> mở bằng Xcode có thể còn lỗi biên dịch nhỏ cần sửa (xem mục "Việc còn lại").

## Yêu cầu

- Xcode 16 trở lên (dự án dùng thư mục đồng bộ của Xcode 16: thêm, bớt file trong `NgheKinh/` là Xcode tự thấy).
- iOS 16 trở lên, Swift 5.

## Chạy thử

1. Mở `NgheKinh.xcodeproj`.
2. Chọn target `NgheKinh` → Signing & Capabilities → chọn Team (tài khoản Apple của bạn).
3. Chọn máy ảo hay iPhone thật rồi bấm Run.

Muốn tạo lại file dự án thì dùng XcodeGen: `brew install xcodegen && xcodegen generate` (theo `project.yml`).

## Cấu trúc

| Thư mục | Nội dung |
| --- | --- |
| `NgheKinh/App` | `NgheKinhApp`, `AppDelegate` (bấm thông báo nhắc tụng thì mở bài), `AppContainer`, `AppModel` (thẻ báo mạng, thông báo), `Router` (tab và các màn hình con), `RootView` (khung app, thanh ở đáy, màn đang phát, màn chờ) |
| `NgheKinh/Config` | `Info.plist`: phát nền, micro, nhận giọng nói, màn mở đầu, `CatalogURL` (để trống: chỉ dùng danh mục đóng gói sẵn) |
| `NgheKinh/Resources` | Asset Catalog (biểu tượng, lá Bồ-đề, ảnh Trang chủ, 11 icon chủ đề, màn mở đầu), `catalog.json`, lời 6 bài kinh |
| `NgheKinh/Util` | Regex theo vị trí UTF-16 như Kotlin, bỏ dấu tiếng Việt, ngày dương, âm lịch, nhãn ngày giờ |
| `NgheKinh/Data` | Mô hình danh mục, đọc danh mục, dữ liệu người dùng (UserDefaults), theo dõi mạng |
| `NgheKinh/Domain` | Chia dòng lời kinh, chữ tự chạy theo nhịp, mục lục, buổi tụng theo số phút, điền tên vào văn khấn và bài sám, năm sinh từ lời nói, lời chạy theo audio, công phu, ngày rằm và ngày vía |
| `NgheKinh/Playback` | Trình phát kinh (AVPlayer, màn hình khoá, lặp bài, hẹn giờ tắt, chỗ nghe dở), lưu audio vào máy khi có Wi-Fi, tiếng chuông tự tạo, ảnh bìa |
| `NgheKinh/Reminder` | Nhắc tụng kinh bằng thông báo (hẹn sẵn 30 ngày) |
| `NgheKinh/YouTube` | Trình phát YouTube chính thức (IFrame API trong WKWebView), oEmbed |
| `NgheKinh/Speech` | Nhận giọng nói tiếng Việt (SFSpeechRecognizer) |
| `NgheKinh/UI/Theme`, `UI/Models`, `UI/Components` | Màu Sáng/Tối, màu màn đang phát theo chủ đề, cỡ chữ, thẻ bài, thanh điều hướng, trình phát nhỏ, lịch công phu, bảng nói thông tin người khấn, nút đỏ "✕ Đóng" |
| `NgheKinh/UI/Messages` | Hàng đợi thông báo ngắn ("Đã bỏ lưu…", "Nghe tiếp từ…", báo lỗi phát bài) |
| `NgheKinh/UI/Reading` | Màn đọc dùng chung cho bài tụng và văn khấn: chữ tự chạy theo nhịp (đếm ngược, tiếng chuông), đi từng câu, cả bài hay từng câu, đổi nền và kiểu chữ, cỡ chữ, đếm thời gian công phu |
| `NgheKinh/UI/Screens` | Trang chủ (thẻ Hôm nay, lịch công phu), Tìm kiếm (gõ không dấu, nói tên bài), Của tôi, Cài đặt, Chủ đề, Playlist YouTube, Chuyên đề, Tiểu sử, Tụng kinh (mục lục, buổi tụng hôm nay, hồi hướng), Văn khấn (điều cầu nguyện), Trình phát (lời chạy theo audio, lặp, tốc độ, hẹn giờ, danh sách), thẻ "Nghe tiếp từ…" |

## Việc còn lại

1. Mở bằng Xcode trên máy Mac, build và sửa các lỗi biên dịch còn sót (mã chưa qua trình biên dịch).
2. Chạy thử trên iPhone: phát nền khi khoá màn hình, chữ tự chạy và tiếng chuông, nhắc tụng kinh, nói giọng nói,
   video YouTube.

## Khác với bản Android

- Không dùng nút âm lượng làm "Câu tiếp", không có cửa sổ nổi cho video: iPhone không cho làm.
- Nhắc giờ được hẹn sẵn cho 30 ngày tới, mỗi lần mở lại hay ra khỏi app thì hẹn lại.
- Audio chỉ lưu vào máy khi đang dùng Wi-Fi.
- Video YouTube chỉ phát bằng trình phát chính thức của YouTube (như bản phát hành Android); video trong "Nghe gần
  đây" mở bằng app YouTube.
- Câu dài hơn cả màn hình (chữ rất to) thì chỉ cuộn tới đầu câu, chưa cuộn theo từng hàng chữ đang đọc như bản Android.
