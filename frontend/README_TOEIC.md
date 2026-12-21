# TOEIC Reading – Sinh viên
Giao diện Flutter dựa trên bản Figma Make. Dữ liệu thật đọc từ FastAPI.
- Chạy backend trước (cổng 8000), xuất bản đề thi trên website giảng viên.
- flutter pub get
- flutter run -d chrome (kiểm thử bằng web)
- flutter devices
- flutter run -d <ID_ANDROID> (Genymotion dùng địa chỉ 10.0.3.2)
- Nếu không kết nối API qua Genymotion: adb reverse tcp:8000 tcp:8000 rồi flutter run -d <ID_ANDROID> --dart-define=API_BASE=http://127.0.0.1:8000/api/v1
- Điểm luyện tập số câu đúng trên 100, không phải điểm TOEIC quy đổi.
