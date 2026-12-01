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

- Nút âm lượng (và remote chụp ảnh Bluetooth) không dùng làm "Câu tiếp": iPhone không có cách chính thức để app bắt
  nút âm lượng; cách lách thì App Store từ chối (mục 2.5.9: không được đổi chức năng nút âm lượng).
- Rời app khi đang phát không hiện cửa sổ nổi có ảnh bìa như Android: iPhone chỉ cho cửa sổ nổi với video. Bài kinh vẫn
  phát tiếp, điều khiển ở màn hình khoá, Trung tâm điều khiển và Dynamic Island.
- Thẻ mất mạng không có nút "Bật Wi-Fi, 4G": iPhone không cho app mở thẳng trang Wi-Fi, nên thẻ ghi cách bật.
- Không có quyền "Báo thức và lời nhắc" và thẻ "Thông báo khi đang phát": iPhone nhắc đúng giờ sẵn, điều khiển phát
  luôn có ở màn hình khoá.
- Nhắc giờ được hẹn sẵn cho 60 ngày tới (mỗi app giữ được tối đa 64 lời nhắc chờ), mỗi lần mở lại hay ra khỏi app thì
  hẹn lại; Android thì tới giờ mới soạn lời nhắc.
- Audio chỉ lưu vào máy khi đang dùng Wi-Fi, tải trọn bài sau 30 giây nghe; Android lưu ngay phần đang phát ở mọi mạng.
- Video YouTube chỉ phát bằng trình phát chính thức của YouTube, như bản phát hành Android (trình phát trong app chỉ có
  ở bản thử nghiệm Android); video trong "Nghe gần đây" mở bằng app YouTube.
