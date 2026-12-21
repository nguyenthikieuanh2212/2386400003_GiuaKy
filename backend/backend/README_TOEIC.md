# API TOEIC Reading – 2386400003
Bổ sung cho FastAPI starter của giảng viên. Giữ cấu trúc app/main.py và app/api/main.py của template, bổ sung router TOEIC, importer Word và kết nối pyodbc. Router demo đăng nhập, users, items của template không được kích hoạt cho bài thi này.

## Chạy trên Windows
Tại thư mục gốc dự án:
```powershell
cd backend\backend
python -m pip install -r requirements-toeic.txt
python -m uvicorn app.main:app --host 0.0.0.0 --port 8000
```
Health: http://127.0.0.1:8000/api/v1/health
Swagger: http://127.0.0.1:8000/docs

SQL Server: LAPTOP-QLEMC72D, Windows Authentication, ODBC Driver 17, TOEIC_2386400003. Nếu dùng máy khác, trước khi chạy uvicorn gán `$env:SQLSERVER_HOST='TEN_SERVER'` và tùy chọn SQLSERVER_DATABASE, SQLSERVER_DRIVER. Không cần mật khẩu. Script database_toeic.sql dành cho máy mới; không chạy lại trên database đã tạo đủ 7 bảng.

Điểm tính số câu đúng trên 100 (không quy đổi điểm TOEIC chính thức). Các API không yêu cầu đăng nhập, CORS mở để demo cục bộ; không dùng cho triển khai Internet công khai. Quá hạn quá 30 giây, bài chưa nộp được xử lý bỏ qua. Dữ liệu chọn lưu tạm trong app đến khi nộp.
