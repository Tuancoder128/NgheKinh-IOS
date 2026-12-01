# Nghe Kinh – iOS

Bản iOS (SwiftUI) của Nghe Kinh, chuyển từ bản Android
([Tuancoder128/NgheKinh](https://github.com/Tuancoder128/NgheKinh)).

> **Đang viết dở, chưa chạy được:** chưa có khung chính, các màn hình và file dự án Xcode.

## Yêu cầu

- Xcode 16 trở lên (dự án dùng thư mục đồng bộ của Xcode 16).
- iOS 16 trở lên, Swift 5.

## Đã có

| Thư mục | Nội dung |
| --- | --- |
| `NgheKinh/Resources` | Asset Catalog (biểu tượng, lá Bồ-đề, ảnh Trang chủ, 11 icon chủ đề, màn mở đầu), `catalog.json`, lời 6 bài kinh |
| `NgheKinh/Util` | Regex theo vị trí UTF-16 như Kotlin, bỏ dấu tiếng Việt, ngày dương, âm lịch, nhãn ngày giờ |
| `NgheKinh/Data` | Mô hình danh mục, đọc danh mục, dữ liệu người dùng (UserDefaults), theo dõi mạng |
| `NgheKinh/Domain` | Chia dòng lời kinh, chữ tự chạy theo nhịp, mục lục, buổi tụng theo số phút, điền tên vào văn khấn và bài sám, năm sinh từ lời nói, lời chạy theo audio, công phu, ngày rằm và ngày vía |
| `NgheKinh/Playback` | Trình phát kinh (AVPlayer, màn hình khoá, lặp bài, hẹn giờ tắt, chỗ nghe dở), lưu audio vào máy khi có Wi-Fi, tiếng chuông tự tạo, ảnh bìa |
| `NgheKinh/Reminder` | Nhắc tụng kinh bằng thông báo (hẹn sẵn 30 ngày) |
| `NgheKinh/YouTube` | Trình phát YouTube chính thức (IFrame API trong WKWebView), oEmbed |
| `NgheKinh/Speech` | Nhận giọng nói tiếng Việt (SFSpeechRecognizer) |
| `NgheKinh/UI/Theme`, `UI/Models`, `UI/Components` | Màu Sáng/Tối, cỡ chữ, thẻ bài, thanh điều hướng, trình phát nhỏ, lịch công phu, bảng nói thông tin người khấn, nút đỏ "✕ Đóng" |

## Còn lại

1. `UI/Messages`: hàng đợi thông báo (snackbar, "Nghe tiếp từ…").
2. `App`: `NgheKinhApp`, `AppDelegate` (bấm thông báo nhắc tụng thì mở bài), `AppContainer`, `AppModel`, `Router`,
   `RootView`.
3. Các màn hình: Trang chủ (thẻ Hôm nay, lịch công phu), Tìm kiếm, Của tôi, Cài đặt, Chủ đề, Playlist YouTube,
   Chuyên đề, Tiểu sử, màn đọc dùng chung (chữ chạy, đi từng câu, đổi nền chữ), Văn khấn, Tụng kinh (mục lục, hồi
   hướng), Trình phát (lời chạy theo audio, bảng lặp, tốc độ, hẹn giờ, danh sách), thẻ "Nghe tiếp từ…".
4. `NgheKinh.xcodeproj`, `project.yml` (XcodeGen), `Config/Info.plist` (phát nền, micro, nhận giọng nói, màn mở đầu).
5. Soát lại toàn bộ mã và build thử trên máy Mac.

## Khác với bản Android

- Không dùng nút âm lượng làm "Câu tiếp", không có cửa sổ nổi cho video: iPhone không cho làm.
- Nhắc giờ được hẹn sẵn cho 30 ngày tới, mỗi lần mở lại thì hẹn lại.
- Audio chỉ lưu vào máy khi đang dùng Wi-Fi.
- Video YouTube chỉ phát bằng trình phát chính thức của YouTube (như bản phát hành Android).
