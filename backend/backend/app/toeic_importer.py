"""Read and validate the MSSV-tagged Word document before saving anything."""
from base64 import b64encode
from dataclasses import dataclass
from io import BytesIO
import re
from zipfile import ZipFile

from docx import Document

PREFIX = "2386400003"
TAG = re.compile(r"^\[" + PREFIX + r"_([A-Z_]+)\](?:\s+(.*))?$", re.S)
RANGES = {5: (101, 130), 6: (131, 146), 7: (147, 200)}
MAX_BYTES = 40 * 1024 * 1024


class ImportFormatError(ValueError):
    pass


@dataclass
class Token:
    kind: str
    tag: str
    value: str
    paragraph: int


def tokenize(data: bytes) -> list[Token]:
    if len(data) > MAX_BYTES:
        raise ImportFormatError("File Word vượt quá 40 MB.")
    try:
        with ZipFile(BytesIO(data)) as archive:
            if sum(item.file_size for item in archive.infolist()) > 150 * 1024 * 1024:
                raise ImportFormatError("File Word giải nén quá lớn.")
        document = Document(BytesIO(data))
    except ImportFormatError:
        raise
    except Exception as exc:
        raise ImportFormatError("Không đọc được file .docx. Hãy kiểm tra định dạng file.") from exc

    tokens = []
    for index, paragraph in enumerate(document.paragraphs, 1):
        value = paragraph.text.strip()
        match = TAG.fullmatch(value)
        if match:
            tokens.append(Token("tag", match[1], match[2] or "", index))
        elif value:
            if value.startswith("[" + PREFIX + "_") or re.match(r"^\[\d{10}_", value):
                raise ImportFormatError(f"Thẻ sai định dạng tại đoạn {index}: {value[:100]}")
            tokens.append(Token("text", "", value, index))

        for blip in paragraph._p.xpath(".//a:blip"):
            relationship = blip.get("{http://schemas.openxmlformats.org/officeDocument/2006/relationships}embed")
            if not relationship or relationship not in paragraph.part.related_parts:
                raise ImportFormatError(f"Ảnh không được nhúng trực tiếp tại đoạn {index}.")
            part = paragraph.part.related_parts[relationship]
            if part.content_type not in ("image/png", "image/jpeg", "image/gif", "image/webp", "image/bmp"):
                raise ImportFormatError(f"Định dạng ảnh không hỗ trợ tại đoạn {index}.")
            uri = f"data:{part.content_type};base64,{b64encode(part.blob).decode('ascii')}"
            tokens.append(Token("image", "", uri, index))
    return tokens


class Parser:
    def __init__(self, tokens: list[Token]):
        self.tokens = tokens
        self.pos = 0

    def peek(self, tag: str) -> bool:
        return self.pos < len(self.tokens) and self.tokens[self.pos].kind == "tag" and self.tokens[self.pos].tag == tag

    def expect(self, tag: str, *, needs_value: bool = False) -> str:
        if self.pos >= len(self.tokens):
            raise ImportFormatError(f"Thiếu thẻ [{PREFIX}_{tag}] ở cuối file.")
        token = self.tokens[self.pos]
        if token.kind != "tag" or token.tag != tag:
            found = token.tag if token.kind == "tag" else token.kind
            raise ImportFormatError(f"Đoạn {token.paragraph}: cần thẻ [{PREFIX}_{tag}], tìm thấy {found}.")
        self.pos += 1
        value = token.value.strip()
        if needs_value and not value:
            raise ImportFormatError(f"Đoạn {token.paragraph}: thẻ {tag} thiếu giá trị.")
        if not needs_value and value:
            raise ImportFormatError(f"Đoạn {token.paragraph}: thẻ {tag} không được kèm giá trị.")
        return value

    def content(self, images: bool = False) -> list[dict]:
        content = []
        while self.pos < len(self.tokens) and self.tokens[self.pos].kind != "tag":
            token = self.tokens[self.pos]
            if token.kind == "image" and not images:
                raise ImportFormatError(f"Ảnh không nằm trong thẻ READING tại đoạn {token.paragraph}.")
            content.append({"type": token.kind, "content": token.value})
            self.pos += 1
        return content

    def read_question(self, part: int, number: int, group_label: str | None) -> dict:
        actual = self.expect("QUESTION", needs_value=True)
        if actual != str(number):
            raise ImportFormatError(f"Sai thứ tự câu hỏi: cần câu {number}, nhận được {actual}.")
        text = "\n".join(item["content"] for item in self.content())
        if part != 6 and not text:
            raise ImportFormatError(f"Câu {number}: thiếu nội dung câu hỏi.")
        # Part 6's question number refers to the numbered blank in the reading.
        options = [{"key": key, "text": self.expect(key, needs_value=True)} for key in "ABCD"]
        correct = self.expect("CORRECT", needs_value=True)
        if correct not in ("A", "B", "C", "D"):
            raise ImportFormatError(f"Câu {number}: đáp án đúng phải là A, B, C hoặc D.")
        hint = self.expect("HINT", needs_value=True)
        shuffle_question = self.expect("SHUFFLE_QUESTION", needs_value=True)
        shuffle_answer = self.expect("SHUFFLE_ANSWER", needs_value=True)
        if shuffle_question not in ("0", "1") or shuffle_answer not in ("0", "1"):
            raise ImportFormatError(f"Câu {number}: thẻ hoán vị phải là 0 hoặc 1.")
        if part in (6, 7) and shuffle_question != "0":
            raise ImportFormatError(f"Câu {number}: không được hoán vị thứ tự câu hỏi theo bài đọc.")
        self.expect("END_QUESTION")
        return {
            "number": number, "part": part, "group_label": group_label, "text": text,
            "options": options, "correct": correct, "hint": hint,
            "shuffle_question": shuffle_question == "1", "shuffle_answer": shuffle_answer == "1",
        }

    def parse(self) -> dict:
        title = self.expect("EXAM", needs_value=True)
        if len(title) > 255:
            raise ImportFormatError("Tên đề thi không được dài hơn 255 ký tự.")
        if self.expect("DURATION", needs_value=True) != "75":
            raise ImportFormatError("Thời gian TOEIC Reading phải là 75 phút.")
        groups, questions = [], []
        for part, (first, last) in RANGES.items():
            if self.expect("PART", needs_value=True) != str(part):
                raise ImportFormatError(f"Thiếu Part {part} hoặc không đúng thứ tự Part 5, 6, 7.")
            number = first
            if part == 5:
                for number in range(first, last + 1):
                    questions.append(self.read_question(part, number, None))
            else:
                while number <= last:
                    label = self.expect("GROUP", needs_value=True)
                    match = re.fullmatch(r"(\d+)\s*[-–]\s*(\d+)", label)
                    if not match or int(match[1]) != number or not number <= int(match[2]) <= last:
                        raise ImportFormatError(f"Nhóm bài đọc sai phạm vi: {label}. Cần bắt đầu ở câu {number}.")
                    end = int(match[2])
                    self.expect("READING")
                    reading = self.content(images=True)
                    if not reading:
                        raise ImportFormatError(f"Nhóm {label}: thiếu nội dung bài đọc.")
                    self.expect("END_READING")
                    groups.append({"part": part, "label": label, "reading": reading})
                    while number <= end:
                        questions.append(self.read_question(part, number, label))
                        number += 1
                    self.expect("END_GROUP")
            self.expect("END_PART")
        self.expect("END_EXAM")
        if self.pos != len(self.tokens):
            raise ImportFormatError("Có nội dung thừa sau END_EXAM.")
        return {"title": title, "duration": 75, "groups": groups, "questions": questions}


def parse_exam(data: bytes) -> dict:
    return Parser(tokenize(data)).parse()
