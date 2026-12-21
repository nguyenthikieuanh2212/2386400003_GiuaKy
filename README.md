# HỆ THỐNG QUẢN LÝ VÀ THI TRẮC NGHIỆM TOEIC READING

## THÔNG TIN SINH VIÊN

- Họ và tên: Nguyễn Thị Kiều Anh
- MSSV: 2386400003
- Lớp: 23DKHA1
- Môn học: Lập trình trên thiết bị di động
- Bài thi giữa kỳ

## 1. Giới thiệu đề tài

Xây dựng hệ thống quản lý và thi trắc nghiệm TOEIC Reading trên Web và Mobile App.

Giảng viên có thể import đề thi từ file Word, chỉnh sửa nội dung câu hỏi, xuất bản đề thi và thống kê kết quả. Sinh viên có thể chọn đề thi, làm bài, nộp bài và xem kết quả.

Project được phát triển dựa trên bộ mã nguồn full-stack-fastapi.zip do giảng viên cung cấp. Em giữ lại cấu trúc chính của template, chỉnh sửa và bổ sung các chức năng phù hợp với đề tài TOEIC, đồng thời xây dựng ứng dụng Flutter dành cho sinh viên.

## 2. Công nghệ sử dụng

- Backend: Python, FastAPI.
- Web Giảng viên: React, TypeScript, Vite.
- Mobile App: Flutter, Dart.
- Cơ sở dữ liệu: SQL Server.
- Thiết kế giao diện: Google Stitch, Figma Make.
- Máy ảo: Android Studio Emulator (Android 13).

## 3. Cấu trúc thư mục

```text
2386400003_GiuaKy/
├── backend/
│   ├── backend/          # Backend FastAPI
│   │   ├── app/
│   │   ├── database_toeic.sql
│   │   └── requirements-toeic.txt
│   ├── frontend/         # Web Giảng viên
│   ├── packages/
│   ├── scripts/
│   └── ...
├── frontend/             # Flutter dành cho sinh viên
│   ├── android/
│   ├── lib/
│   │   └── main.dart
│   └── pubspec.yaml
├── 2386400003_Reading_v05.docx
└── README.md
```

## 4. Các chức năng đã thực hiện

### Giảng viên

- Import file Word và tạo đề thi.
- Xem và chỉnh sửa nội dung câu hỏi.
- Chỉnh sửa phương án trả lời, đáp án và gợi ý.
- Xuất bản đề thi.
- Thống kê số lượt thi, điểm trung bình và 10 câu hỏi bị trả lời sai nhiều nhất.

### Sinh viên

- Hiển thị danh sách đề thi đã được xuất bản.
- Chọn đề thi và bắt đầu làm bài.
- Lựa chọn, thay đổi đáp án và chuyển câu hỏi.
- Hiển thị thời gian làm bài còn lại.
- Nộp bài và xem kết quả.
- Xem lại đáp án sau khi thi.

## 5. Hướng dẫn cài đặt

### 5.1. Chuẩn bị môi trường

- Python và pip.
- Node.js và npm.
- SQL Server và SQL Server Management Studio (SSMS).
- ODBC Driver 17 for SQL Server.
- Flutter SDK và Android SDK.
- Android Studio Emulator hoặc máy ảo Android phù hợp.
- Visual Studio Code.

Tải project từ GitHub:

```powershell
git clone https://github.com/nguyenthikieuanh2212/2386400003_GiuaKy.git
cd 2386400003_GiuaKy
```

Các lệnh bên dưới được thực hiện trên PowerShell từ thư mục gốc của project.

### 5.2. Tạo cơ sở dữ liệu

Mở SQL Server Management Studio và kết nối bằng Windows Authentication.

Mở file:

```text
backend/backend/database_toeic.sql
```

Chạy script để tạo cơ sở dữ liệu TOEIC_2386400003 gồm 7 bảng:

- Exams
- ReadingGroups
- ReadingContents
- Questions
- Options
- Attempts
- AttemptAnswers

Nếu cơ sở dữ liệu đã được tạo đầy đủ thì không cần chạy lại script.

### 5.3. Chạy Backend FastAPI

Mở Terminal 1:

```powershell
cd backend\backend
python -m pip install -r requirements-toeic.txt
```

Cấu hình kết nối SQL Server:

```powershell
$env:SQLSERVER_HOST = "TEN_SERVER_CUA_MAY"
$env:SQLSERVER_DATABASE = "TOEIC_2386400003"
$env:SQLSERVER_DRIVER = "ODBC Driver 17 for SQL Server"
```

Thay TEN_SERVER_CUA_MAY bằng tên SQL Server thực tế trên máy đang sử dụng.

Chạy Backend:

```powershell
python -m uvicorn app.main:app --host 0.0.0.0 --port 8000
```

Địa chỉ kiểm tra API:

- http://127.0.0.1:8000/api/v1/health
- http://127.0.0.1:8000/docs

Giữ Terminal Backend hoạt động trong quá trình chạy Web và Mobile App.

### 5.4. Chạy Web Giảng viên

Mở Terminal 2 tại thư mục gốc:

```powershell
cd backend\frontend
npm install --workspaces=false
npm run dev -- --host 127.0.0.1
```

Truy cập:

http://127.0.0.1:5173

Các bước sử dụng:

1. Chọn chức năng Import đề thi.
2. Tải file 2386400003_Reading_v05.docx.
3. Kiểm tra và chỉnh sửa nội dung đề thi.
4. Xuất bản đề thi để sinh viên có thể làm bài.
5. Xem thống kê sau khi sinh viên nộp bài.

Nếu cài đặt trên máy mới thì cần import và xuất bản lại đề thi vì dữ liệu được lưu trong SQL Server trên từng máy.

### 5.5. Chạy ứng dụng Flutter

Mở Android Studio, vào Device Manager và khởi động máy ảo Android.

Máy ảo được sử dụng khi thực hiện bài thi là Small Phone, Android 13 (API 33).

Mở Terminal 3 tại thư mục gốc:

```powershell
cd frontend
flutter pub get
flutter devices
```

Kiểm tra mã thiết bị Android. Ví dụ trên máy của em là emulator-5554.

Kết nối ứng dụng với Backend:

```powershell
adb -s emulator-5554 reverse tcp:8000 tcp:8000
```

Nếu không nhận lệnh adb thì sử dụng đường dẫn đến adb.exe trong Android SDK.

Ví dụ trên máy của em:

```powershell
& "D:\APP\Android\Sdk\platform-tools\adb.exe" -s emulator-5554 reverse tcp:8000 tcp:8000
```

Chạy ứng dụng:

```powershell
flutter run -d emulator-5554 --dart-define=API_BASE=http://127.0.0.1:8000/api/v1
```

Lưu ý:

- Thay emulator-5554 bằng mã thiết bị thực tế nếu khác.
- Thay đường dẫn adb.exe phù hợp với vị trí cài Android SDK.
- Cài bổ sung Android SDK hoặc NDK nếu Gradle yêu cầu.
- Trên máy của em đã cài Android SDK Platform 36 và NDK 28.2.13676358.
- Backend phải hoạt động trước khi chạy ứng dụng Flutter.

## 6. Quy trình kiểm thử

1. Khởi chạy Backend và Web Giảng viên.
2. Import file Word TOEIC Reading v05 gồm 100 câu hỏi, thời gian làm bài 75 phút.
3. Chỉnh sửa nội dung và xuất bản đề thi.
4. Khởi chạy ứng dụng Flutter trên máy ảo Android.
5. Chọn đề thi, làm bài và nộp bài.
6. Kiểm tra kết quả, số câu đúng, sai và bỏ qua.
7. Quay lại Web Giảng viên để kiểm tra thống kê kết quả thi.

Điểm bài thi được tính theo số câu trả lời đúng trên tổng số 100 câu hỏi.

## 7. Một số lưu ý khi chạy project

- Cần kiểm tra kết nối SQL Server nếu Backend báo lỗi.
- Khi Web hoặc Mobile App báo lỗi kết nối, kiểm tra Backend có đang chạy ở cổng 8000 hay không.
- Nếu ứng dụng không hiển thị đề thi, kiểm tra đề thi đã được xuất bản chưa và kết nối adb reverse.
- Không cần chạy lại script tạo database hoặc import lại đề thi nếu dữ liệu đã tồn tại.
- Hệ thống phục vụ kiểm thử cục bộ, chưa triển khai trên Internet.

## 8. Kết quả thực hiện

Đã hoàn thành các chức năng quản lý đề thi trên Web Giảng viên và các chức năng làm bài, nộp bài, xem kết quả trên ứng dụng Flutter.

Ứng dụng sinh viên đã được chạy và kiểm thử trên máy ảo Android. Kết quả làm bài được lưu trong SQL Server và hiển thị trên giao diện thống kê của giảng viên.