"""API đề thi, import Word, làm bài và thống kê."""
from datetime import datetime, timezone, timedelta
import json
import random
from typing import Literal

from fastapi import APIRouter, File, HTTPException, UploadFile
from pydantic import BaseModel

from app.toeic_db import connection, rows, one, execute, insert
from app.toeic_importer import parse_exam, ImportFormatError, MAX_BYTES

router = APIRouter(tags=["TOEIC"])
KEYS = "ABCD"


def now():
    return datetime.now(timezone.utc).replace(tzinfo=None)


def summary(conn, exam_id):
    item = one(conn, """SELECT e.id, e.title, e.duration, e.is_published,
        (SELECT COUNT(*) FROM Questions q WHERE q.exam_id=e.id) AS question_count
        FROM Exams e WHERE e.id=?""", exam_id)
    if item is None:
        raise HTTPException(404, "Không tìm thấy đề thi.")
    item["is_published"] = bool(item["is_published"])
    return item


def exam_list(conn, published=False):
    sql = """SELECT e.id, e.title, e.duration, e.is_published,
        (SELECT COUNT(*) FROM Questions q WHERE q.exam_id=e.id) AS question_count FROM Exams e"""
    result = rows(conn, sql + (" WHERE e.is_published=1" if published else "") + " ORDER BY e.id DESC")
    for e in result:
        e["is_published"] = bool(e["is_published"])
    return result


def detail(conn, exam_id):
    exam = summary(conn, exam_id)
    exam["groups"] = rows(conn, "SELECT id, part, label FROM ReadingGroups WHERE exam_id=? ORDER BY id", exam_id)
    for g in exam["groups"]:
        g["reading"] = rows(conn, "SELECT [type], [content] FROM ReadingContents WHERE group_id=? ORDER BY sort_order", g["id"])
    exam["questions"] = rows(conn, """SELECT id, [number], part, group_id, [text], hint,
        shuffle_question, shuffle_answer FROM Questions WHERE exam_id=? ORDER BY [number]""", exam_id)
    all_options = rows(conn, """SELECT o.question_id, o.option_key AS [key], o.[text], o.is_correct
        FROM [Options] o JOIN Questions q ON o.question_id=q.id WHERE q.exam_id=? ORDER BY o.option_key""", exam_id)
    by_question = {}
    for option in all_options:
        by_question.setdefault(option["question_id"], []).append(option)
    for q in exam["questions"]:
        options = by_question.get(q["id"], [])
        q["options"] = [{"key": o["key"], "text": o["text"]} for o in options]
        q["correct"] = next((o["key"] for o in options if o["is_correct"]), None)
        q["shuffle_question"] = bool(q["shuffle_question"])
        q["shuffle_answer"] = bool(q["shuffle_answer"])
    return exam


@router.get("/health")
def health():
    with connection() as conn:
        result = one(conn, "SELECT DB_NAME() AS database_name")
        return {"status": "ok", "database": result["database_name"]}


@router.get("/exams")
def exams():
    with connection() as conn:
        return exam_list(conn)


@router.post("/exams/import", status_code=201)
def import_exam(file: UploadFile = File(...)):
    if not (file.filename or "").lower().endswith(".docx"):
        raise HTTPException(400, "Chỉ nhận file Word .docx.")
    try:
        parsed = parse_exam(file.file.read(MAX_BYTES + 1))
    except ImportFormatError as exc:
        raise HTTPException(400, str(exc)) from exc
    # Chỉ ghi database khi toàn bộ file đã hợp lệ. Một transaction duy nhất.
    with connection() as conn:
        exam_id = insert(conn, "Exams", {"title": parsed["title"], "duration": parsed["duration"], "is_published": False})
        group_ids = {}
        for g in parsed["groups"]:
            gid = insert(conn, "ReadingGroups", {"exam_id": exam_id, "part": g["part"], "label": g["label"]})
            group_ids[g["label"]] = gid
            for i, block in enumerate(g["reading"]):
                insert(conn, "ReadingContents", {"group_id": gid, "type": block["type"], "content": block["content"], "sort_order": i})
        for q in parsed["questions"]:
            qid = insert(conn, "Questions", {
                "exam_id": exam_id, "group_id": group_ids.get(q["group_label"]), "number": q["number"],
                "part": q["part"], "text": q["text"], "hint": q["hint"],
                "shuffle_question": q["shuffle_question"], "shuffle_answer": q["shuffle_answer"]
            })
            for o in q["options"]:
                insert(conn, "Options", {"question_id": qid, "option_key": o["key"], "text": o["text"], "is_correct": o["key"] == q["correct"]})
        return summary(conn, exam_id)


@router.get("/exams/{exam_id}")
def get_exam(exam_id: int):
    with connection() as conn:
        return detail(conn, exam_id)


class OptionEdit(BaseModel):
    key: Literal["A", "B", "C", "D"]
    text: str


class QuestionEdit(BaseModel):
    text: str
    hint: str
    correct: Literal["A", "B", "C", "D"]
    options: list[OptionEdit]


@router.put("/exams/{exam_id}/questions/{qid}")
def update_question(exam_id: int, qid: int, data: QuestionEdit):
    if sorted(o.key for o in data.options) != list(KEYS) or any(not o.text.strip() for o in data.options):
        raise HTTPException(400, "Phải đủ bốn đáp án A, B, C, D và không được trống.")
    if not data.hint.strip():
        raise HTTPException(400, "Gợi ý không được trống.")
    with connection() as conn:
        q = one(conn, "SELECT part FROM Questions WHERE id=? AND exam_id=?", qid, exam_id)
        if q is None:
            raise HTTPException(404, "Không tìm thấy câu hỏi.")
        if q["part"] != 6 and not data.text.strip():
            raise HTTPException(400, "Nội dung câu hỏi không được trống.")
        execute(conn, "UPDATE Questions SET [text]=?, hint=? WHERE id=?", data.text, data.hint, qid)
        for o in data.options:
            execute(conn, "UPDATE [Options] SET [text]=?, is_correct=? WHERE question_id=? AND option_key=?", o.text, o.key == data.correct, qid, o.key)
        return {"message": "Đã lưu câu hỏi."}


@router.post("/exams/{exam_id}/publish")
def publish(exam_id: int):
    with connection() as conn:
        item = summary(conn, exam_id)
        if item["question_count"] != 100:
            raise HTTPException(400, "Đề thi phải đủ 100 câu.")
        execute(conn, "UPDATE Exams SET is_published=0 WHERE is_published=1")
        execute(conn, "UPDATE Exams SET is_published=1 WHERE id=?", exam_id)
        return summary(conn, exam_id)


@router.get("/exams/{exam_id}/stats")
def stats(exam_id: int):
    with connection() as conn:
        summary(conn, exam_id)
        result = one(conn, """SELECT COUNT(*) AS attempt_count,
            AVG(score) AS average_score FROM Attempts WHERE exam_id=? AND submitted_at IS NOT NULL""", exam_id)
        wrong = rows(conn, """SELECT TOP 10 q.[number], q.[text], COUNT(*) AS wrong_count
            FROM AttemptAnswers a JOIN Questions q ON a.question_id=q.id
            JOIN Attempts t ON a.attempt_id=t.id
            WHERE t.exam_id=? AND t.submitted_at IS NOT NULL AND a.selected_key IS NOT NULL AND a.is_correct=0
            GROUP BY q.[number], q.[text] ORDER BY COUNT(*) DESC, q.[number]""", exam_id)
        result["average_score"] = round(float(result["average_score"] or 0), 2)
        result["top_wrong"] = wrong
        return result


@router.get("/student/exams")
def student_exams():
    with connection() as conn:
        return exam_list(conn, True)


def randomize(questions):
    # Chỉ đảo các câu Part 5 được phép; câu nhóm Part 6/7 giữ nguyên.
    shuffled = [q for q in questions if q["part"] == 5 and q["shuffle_question"]]
    random.shuffle(shuffled)
    ordered = [shuffled.pop() if q["part"] == 5 and q["shuffle_question"] else q for q in questions]
    for q in ordered:
        if q["shuffle_answer"]:
            random.shuffle(q["options"])
    return ordered


@router.post("/student/exams/{exam_id}/start")
def start(exam_id: int):
    with connection() as conn:
        exam = detail(conn, exam_id)
        if not exam["is_published"]:
            raise HTTPException(403, "Đề thi chưa được xuất bản.")
        if len(exam["questions"]) != 100:
            raise HTTPException(400, "Đề thi chưa đủ 100 câu.")
        exam["questions"] = randomize(exam["questions"])
        # Lưu snapshot để sửa đề không làm thay đổi đáp án của lượt thi cũ.
        snapshot = json.dumps({"duration": exam["duration"], "questions": exam["questions"]}, ensure_ascii=False)
        attempt_id = insert(conn, "Attempts", {"exam_id": exam_id, "started_at": now(), "snapshot": snapshot})
        for q in exam["questions"]:
            q.pop("correct", None)
        return {"attempt_id": attempt_id, "exam": exam, "duration": exam["duration"], "remaining_seconds": exam["duration"] * 60}


class Submission(BaseModel):
    answers: dict[int, Literal["A", "B", "C", "D"]]


def grade(questions, answers):
    details = []
    for q in questions:
        selected = answers.get(q["id"])
        correct = q["correct"]
        details.append({
            "question_id": q["id"], "number": q["number"], "part": q["part"],
            "text": q["text"], "options": q["options"], "hint": q["hint"],
            "selected": selected, "correct": correct,
            "is_correct": None if selected is None else selected == correct,
        })
    good = sum(d["is_correct"] is True for d in details)
    wrong = sum(d["is_correct"] is False for d in details)
    skipped = len(details) - good - wrong
    return {"score": good, "total": len(details), "correct_count": good, "wrong_count": wrong,
            "skipped_count": skipped, "details": details}


@router.post("/student/attempts/{attempt_id}/submit")
def submit(attempt_id: int, data: Submission):
    with connection() as conn:
        # Khóa lượt thi trong transaction, tránh nộp trùng đồng thời.
        attempt = one(conn, "SELECT * FROM Attempts WITH (UPDLOCK, ROWLOCK) WHERE id=?", attempt_id)
        if attempt is None:
            raise HTTPException(404, "Không tìm thấy lượt thi.")
        snapshot = json.loads(attempt["snapshot"])
        questions = snapshot["questions"]
        permitted = {q["id"] for q in questions}
        if attempt["submitted_at"] is not None:
            saved = rows(conn, "SELECT question_id, selected_key FROM AttemptAnswers WHERE attempt_id=?", attempt_id)
            return grade(questions, {a["question_id"]: a["selected_key"] for a in saved})
        if set(data.answers) - permitted:
            raise HTTPException(400, "Có câu trả lời không thuộc đề thi.")
        # Cho phép 30 giây truyền dữ liệu khi app tự nộp lúc hết giờ.
        deadline = attempt["started_at"] + timedelta(minutes=snapshot["duration"], seconds=30)
        answers = data.answers if now() <= deadline else {}
        result = grade(questions, answers)
        for d in result["details"]:
            insert(conn, "AttemptAnswers", {
                "attempt_id": attempt_id, "question_id": d["question_id"],
                "selected_key": d["selected"], "correct_key": d["correct"], "is_correct": d["is_correct"]
            })
        execute(conn, """UPDATE Attempts SET submitted_at=?, correct_count=?, wrong_count=?,
                 skipped_count=?, score=? WHERE id=?""", now(), result["correct_count"],
                 result["wrong_count"], result["skipped_count"], result["score"], attempt_id)
        return result
