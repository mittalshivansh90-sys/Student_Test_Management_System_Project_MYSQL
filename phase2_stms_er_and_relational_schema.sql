-- ============================================================================
-- STUDENT TEST MANAGEMENT SYSTEM (STMS)
-- Phase 2: Entity Relationship Modeling & Relational Table Specification
-- Student: Shivansh (Roll No.: 2510993635) | B.E. CSE (AI & ML)
-- ============================================================================
-- NOTE: This script represents the pre-normalization relational schema mapped
-- directly from the Phase 2 ER diagram (13 tables, before 1NF/BCNF splits).
-- ============================================================================

CREATE DATABASE IF NOT EXISTS STMS;
USE STMS;

SET FOREIGN_KEY_CHECKS = 0;
DROP TABLE IF EXISTS EVALUATION_LOG;
DROP TABLE IF EXISTS PROCTOR_AUDIT;
DROP TABLE IF EXISTS RESPONSE;
DROP TABLE IF EXISTS TEST_ATTEMPT;
DROP TABLE IF EXISTS UNDERTAKES;
DROP TABLE IF EXISTS TEST_SCHEDULE;
DROP TABLE IF EXISTS CONTAINS_QUESTION;
DROP TABLE IF EXISTS TEST;
DROP TABLE IF EXISTS QUESTION_BANK;
DROP TABLE IF EXISTS ENROLLS_IN;
DROP TABLE IF EXISTS COURSE;
DROP TABLE IF EXISTS INSTRUCTOR;
DROP TABLE IF EXISTS STUDENT;
SET FOREIGN_KEY_CHECKS = 1;

-- 1. STUDENT (with multivalued PhoneNumbers stored simply as VARCHAR)
CREATE TABLE STUDENT (
    StudentID VARCHAR(15) PRIMARY KEY,
    FirstName VARCHAR(50) NOT NULL,
    LastName VARCHAR(50) NOT NULL,
    Email VARCHAR(100) UNIQUE NOT NULL,
    EnrollmentYear INT NOT NULL CHECK (EnrollmentYear >= 2000),
    PhoneNumbers VARCHAR(50) NULL
);

-- 2. INSTRUCTOR
CREATE TABLE INSTRUCTOR (
    InstructorID VARCHAR(15) PRIMARY KEY,
    FullName VARCHAR(100) NOT NULL,
    Email VARCHAR(100) UNIQUE NOT NULL,
    Department VARCHAR(50) NOT NULL,
    Designation VARCHAR(50) NOT NULL
);

-- 3. COURSE
CREATE TABLE COURSE (
    CourseCode VARCHAR(15) PRIMARY KEY,
    Title VARCHAR(100) NOT NULL,
    Credits INT NOT NULL CHECK (Credits > 0),
    Department VARCHAR(50) NOT NULL,
    Description TEXT,
    InstructorID VARCHAR(15) NOT NULL,
    FOREIGN KEY (InstructorID) REFERENCES INSTRUCTOR(InstructorID) ON DELETE RESTRICT
);

-- 4. ENROLLS_IN (M:N Relationship)
CREATE TABLE ENROLLS_IN (
    StudentID VARCHAR(15) NOT NULL,
    CourseCode VARCHAR(15) NOT NULL,
    EnrollmentDate DATE NOT NULL,
    SemesterStatus VARCHAR(20) NOT NULL CHECK (SemesterStatus IN ('Active', 'Completed')),
    PRIMARY KEY (StudentID, CourseCode),
    FOREIGN KEY (StudentID) REFERENCES STUDENT(StudentID) ON DELETE CASCADE,
    FOREIGN KEY (CourseCode) REFERENCES COURSE(CourseCode) ON DELETE RESTRICT
);

-- 5. QUESTION_BANK
CREATE TABLE QUESTION_BANK (
    QuestionID VARCHAR(15) PRIMARY KEY,
    Text TEXT NOT NULL,
    Type VARCHAR(20) NOT NULL CHECK (Type IN ('MCQ', 'Coding', 'Essay')),
    Difficulty VARCHAR(15) NOT NULL CHECK (Difficulty IN ('Easy', 'Medium', 'Hard')),
    Marks DECIMAL(4,1) NOT NULL CHECK (Marks > 0),
    InstructorID VARCHAR(15) NOT NULL,
    FOREIGN KEY (InstructorID) REFERENCES INSTRUCTOR(InstructorID) ON DELETE RESTRICT
);

-- 6. TEST
CREATE TABLE TEST (
    TestID VARCHAR(15) PRIMARY KEY,
    Title VARCHAR(120) NOT NULL,
    Duration INT NOT NULL CHECK (Duration > 0),
    TotalMarks DECIMAL(5,1) NOT NULL CHECK (TotalMarks > 0),
    PassingMarks DECIMAL(5,1) NOT NULL CHECK (PassingMarks >= 0),
    InstructorID VARCHAR(15) NOT NULL,
    CONSTRAINT chk_p2_passing_marks CHECK (PassingMarks <= TotalMarks),
    FOREIGN KEY (InstructorID) REFERENCES INSTRUCTOR(InstructorID) ON DELETE RESTRICT
);

-- 7. CONTAINS_QUESTION (M:N Relationship)
CREATE TABLE CONTAINS_QUESTION (
    TestID VARCHAR(15) NOT NULL,
    QuestionID VARCHAR(15) NOT NULL,
    QuestionOrder INT NOT NULL CHECK (QuestionOrder > 0),
    WeightageMarks DECIMAL(4,1) NOT NULL CHECK (WeightageMarks > 0),
    PRIMARY KEY (TestID, QuestionID),
    FOREIGN KEY (TestID) REFERENCES TEST(TestID) ON DELETE CASCADE,
    FOREIGN KEY (QuestionID) REFERENCES QUESTION_BANK(QuestionID) ON DELETE RESTRICT
);

-- 8. TEST_SCHEDULE
CREATE TABLE TEST_SCHEDULE (
    ScheduleID VARCHAR(15) PRIMARY KEY,
    TestID VARCHAR(15) NOT NULL,
    StartDateTime DATETIME NOT NULL,
    EndDateTime DATETIME NOT NULL,
    AccessCode VARCHAR(20) NOT NULL,
    MaxAttempts INT NOT NULL DEFAULT 1 CHECK (MaxAttempts >= 1),
    FOREIGN KEY (TestID) REFERENCES TEST(TestID) ON DELETE RESTRICT
);

-- 9. UNDERTAKES (M:N Relationship)
CREATE TABLE UNDERTAKES (
    StudentID VARCHAR(15) NOT NULL,
    ScheduleID VARCHAR(15) NOT NULL,
    PRIMARY KEY (StudentID, ScheduleID),
    FOREIGN KEY (StudentID) REFERENCES STUDENT(StudentID) ON DELETE CASCADE,
    FOREIGN KEY (ScheduleID) REFERENCES TEST_SCHEDULE(ScheduleID) ON DELETE CASCADE
);

-- 10. TEST_ATTEMPT
CREATE TABLE TEST_ATTEMPT (
    AttemptID VARCHAR(20) PRIMARY KEY,
    ScheduleID VARCHAR(15) NOT NULL,
    StartTimestamp DATETIME NOT NULL,
    EndTimestamp DATETIME,
    Status VARCHAR(20) NOT NULL CHECK (Status IN ('In-Progress', 'Submitted', 'Terminated')),
    TotalScore DECIMAL(5,1) NOT NULL DEFAULT 0.0,
    FOREIGN KEY (ScheduleID) REFERENCES TEST_SCHEDULE(ScheduleID) ON DELETE RESTRICT
);

-- 11. RESPONSE (Weak Entity)
CREATE TABLE RESPONSE (
    AttemptID VARCHAR(20) NOT NULL,
    QuestionID VARCHAR(15) NOT NULL,
    AnswerText TEXT,
    Marks DECIMAL(4,1) NOT NULL CHECK (Marks >= 0),
    EvaluationStatus VARCHAR(20) NOT NULL CHECK (EvaluationStatus IN ('Pending', 'Graded')),
    EvaluationTime DATETIME,
    PRIMARY KEY (AttemptID, QuestionID),
    FOREIGN KEY (AttemptID) REFERENCES TEST_ATTEMPT(AttemptID) ON DELETE CASCADE,
    FOREIGN KEY (QuestionID) REFERENCES QUESTION_BANK(QuestionID) ON DELETE RESTRICT
);

-- 12. PROCTOR_AUDIT
CREATE TABLE PROCTOR_AUDIT (
    AuditID VARCHAR(20) PRIMARY KEY,
    AttemptID VARCHAR(20) NOT NULL,
    Timestamp DATETIME NOT NULL,
    EventType VARCHAR(30) NOT NULL CHECK (EventType IN ('TabSwitch', 'Disconnect', 'WindowChange', 'MultipleFaces', 'NoFaceDetected')),
    SeverityLevel VARCHAR(15) NOT NULL CHECK (SeverityLevel IN ('Low', 'Medium', 'Critical')),
    FOREIGN KEY (AttemptID) REFERENCES TEST_ATTEMPT(AttemptID) ON DELETE CASCADE
);

-- 13. EVALUATION_LOG
CREATE TABLE EVALUATION_LOG (
    LogID VARCHAR(20) PRIMARY KEY,
    AttemptID VARCHAR(20) NOT NULL,
    QuestionID VARCHAR(15) NOT NULL,
    Date DATETIME NOT NULL,
    Comments TEXT,
    MarksAssigned DECIMAL(4,1) NOT NULL CHECK (MarksAssigned >= 0),
    FOREIGN KEY (AttemptID, QuestionID) REFERENCES RESPONSE(AttemptID, QuestionID) ON DELETE CASCADE
);
