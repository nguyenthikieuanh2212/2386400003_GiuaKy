from fastapi import APIRouter

from app.api.routes import toeic

# Giữ APIRouter của template; bài thi không yêu cầu đăng nhập.
api_router = APIRouter()
api_router.include_router(toeic.router)
