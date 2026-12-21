-- Chạy khi cài đặt trên database mới, KHÔNG chạy lại nếu đã có 7 bảng.
IF DB_ID(N'TOEIC_2386400003') IS NULL
    CREATE DATABASE TOEIC_2386400003;
GO
USE TOEIC_2386400003;
GO
CREATE TABLE Exams (
    id INT IDENTITY PRIMARY KEY,
    title NVARCHAR(255) NOT NULL,
    duration INT DEFAULT 75,
    is_published BIT DEFAULT 0
);
CREATE TABLE ReadingGroups (
    id INT IDENTITY PRIMARY KEY,
    exam_id INT NOT NULL REFERENCES Exams(id),
    part INT NOT NULL,
    label NVARCHAR(50) NOT NULL
);
CREATE TABLE ReadingContents (
    id INT IDENTITY PRIMARY KEY,
    group_id INT NOT NULL REFERENCES ReadingGroups(id),
    type NVARCHAR(20) NOT NULL,
    content NVARCHAR(MAX) NOT NULL,
    sort_order INT NOT NULL
);
CREATE TABLE Questions (
    id INT IDENTITY PRIMARY KEY,
    exam_id INT NOT NULL REFERENCES Exams(id),
    group_id INT NULL REFERENCES ReadingGroups(id),
    number INT NOT NULL,
    part INT NOT NULL,
    text NVARCHAR(MAX),
    hint NVARCHAR(MAX),
    shuffle_question BIT DEFAULT 0,
    shuffle_answer BIT DEFAULT 1,
    UNIQUE (exam_id, number)
);
CREATE TABLE Options (
    id INT IDENTITY PRIMARY KEY,
    question_id INT NOT NULL REFERENCES Questions(id),
    option_key CHAR(1) NOT NULL,
    text NVARCHAR(MAX) NOT NULL,
    is_correct BIT DEFAULT 0,
    UNIQUE (question_id, option_key)
);
CREATE TABLE Attempts (
    id INT IDENTITY PRIMARY KEY,
    exam_id INT NOT NULL REFERENCES Exams(id),
    started_at DATETIME2 DEFAULT SYSUTCDATETIME(),
    submitted_at DATETIME2 NULL,
    snapshot NVARCHAR(MAX),
    correct_count INT DEFAULT 0,
    wrong_count INT DEFAULT 0,
    skipped_count INT DEFAULT 0,
    score FLOAT DEFAULT 0
);
CREATE TABLE AttemptAnswers (
    id INT IDENTITY PRIMARY KEY,
    attempt_id INT NOT NULL REFERENCES Attempts(id),
    question_id INT NOT NULL REFERENCES Questions(id),
    selected_key CHAR(1) NULL,
    correct_key CHAR(1) NOT NULL,
    is_correct BIT NULL,
    UNIQUE (attempt_id, question_id)
);
