"""Kết nối database SQL Server dùng Windows Authentication."""
from contextlib import contextmanager
from os import getenv
from fastapi import HTTPException

SQL_SERVER = getenv("SQLSERVER_HOST", "LAPTOP-QLEMC72D")
SQL_DATABASE = getenv("SQLSERVER_DATABASE", "TOEIC_2386400003")
SQL_DRIVER = getenv("SQLSERVER_DRIVER", "ODBC Driver 17 for SQL Server")


@contextmanager
def connection():
    try:
        import pyodbc
        conn = pyodbc.connect(
            f"DRIVER={{{SQL_DRIVER}}};SERVER={SQL_SERVER};"
            f"DATABASE={SQL_DATABASE};Trusted_Connection=yes;",
            timeout=10,
        )
    except Exception as exc:
        raise HTTPException(503, f"Không kết nối được SQL Server: {exc}") from exc
    try:
        yield conn
        conn.commit()
    except Exception:
        conn.rollback()
        raise
    finally:
        conn.close()


def rows(conn, sql, *args):
    cursor = conn.cursor()
    cursor.execute(sql, args)
    columns = [c[0] for c in cursor.description]
    return [dict(zip(columns, row)) for row in cursor.fetchall()]


def one(conn, sql, *args):
    result = rows(conn, sql, *args)
    return result[0] if result else None


def execute(conn, sql, *args):
    return conn.cursor().execute(sql, args)


def insert(conn, table, fields):
    # Tên bảng/cột chỉ được truyền từ mã nguồn, dữ liệu sử dụng tham số.
    cols = ", ".join(f"[{key}]" for key in fields)
    values = ", ".join("?" for _ in fields)
    return execute(conn, f"INSERT INTO [dbo].[{table}] ({cols}) OUTPUT INSERTED.id VALUES ({values})",
                   *fields.values()).fetchone()[0]
