-- ============================================================================
-- STUDENT TEST MANAGEMENT SYSTEM (STMS)
-- Phase 3: Database Normalization (BCNF), DDL, DML & Verification Queries
-- Student: Shivansh (Roll No.: 2510993635) | B.E. CSE (AI & ML)
-- ============================================================================

CREATE DATABASE IF NOT EXISTS STMS;
USE STMS;

-- Drop tables in reverse dependency order if re-running the script
SET FOREIGN_KEY_CHECKS = 0;
DROP TABLE IF EXISTS EVALUATION_LOG;
DROP TABLE IF EXISTS PROCTOR_AUDIT;
DROP TABLE IF EXISTS RESPONSE;
DROP TABLE IF EXISTS TEST_ATTEMPT;
DROP TABLE IF EXISTS SCHEDULE_STUDENT_ELIGIBILITY;
DROP TABLE IF EXISTS TEST_SCHEDULE;
DROP TABLE IF EXISTS TEST_QUESTION;
DROP TABLE IF EXISTS TEST;
DROP TABLE IF EXISTS QUESTION_BANK;
DROP TABLE IF EXISTS ENROLLMENT;
DROP TABLE IF EXISTS COURSE;
DROP TABLE IF EXISTS INSTRUCTOR;
DROP TABLE IF EXISTS STUDENT_PHONE;
DROP TABLE IF EXISTS STUDENT;
SET FOREIGN_KEY_CHECKS = 1;

-- ============================================================================
-- 1. DDL: CREATE TABLE STATEMENTS (14 BCNF TABLES)
-- ============================================================================

-- 1. Student Master Table
CREATE TABLE STUDENT (
    StudentID VARCHAR(15) PRIMARY KEY,
    FirstName VARCHAR(50) NOT NULL,
    LastName VARCHAR(50) NOT NULL,
    Email VARCHAR(100) UNIQUE NOT NULL,
    EnrollmentYear INT NOT NULL CHECK (EnrollmentYear >= 2000)
);

-- 2. Decomposed Multivalued Student Contact Numbers (1NF)
CREATE TABLE STUDENT_PHONE (
    StudentID VARCHAR(15) NOT NULL,
    PhoneNumber VARCHAR(15) NOT NULL,
    PRIMARY KEY (StudentID, PhoneNumber),
    FOREIGN KEY (StudentID) REFERENCES STUDENT(StudentID) ON DELETE CASCADE
);

-- 3. Faculty Instructor Master Table
CREATE TABLE INSTRUCTOR (
    InstructorID VARCHAR(15) PRIMARY KEY,
    FullName VARCHAR(100) NOT NULL,
    Email VARCHAR(100) UNIQUE NOT NULL,
    Department VARCHAR(50) NOT NULL,
    Designation VARCHAR(50) NOT NULL
);

-- 4. Course Catalog Table
CREATE TABLE COURSE (
    CourseCode VARCHAR(15) PRIMARY KEY,
    Title VARCHAR(100) NOT NULL,
    Credits INT NOT NULL CHECK (Credits > 0 AND Credits <= 10),
    Department VARCHAR(50) NOT NULL,
    Description TEXT,
    InstructorID VARCHAR(15) NOT NULL,
    FOREIGN KEY (InstructorID) REFERENCES INSTRUCTOR(InstructorID) ON DELETE RESTRICT
);

-- 5. Student Course Enrollment (M:N Associative Table)
CREATE TABLE ENROLLMENT (
    StudentID VARCHAR(15) NOT NULL,
    CourseCode VARCHAR(15) NOT NULL,
    EnrollmentDate DATE NOT NULL DEFAULT (CURRENT_DATE),
    SemesterStatus VARCHAR(20) NOT NULL CHECK (SemesterStatus IN ('Enrolled', 'Active', 'Completed', 'Withdrawn')),
    PRIMARY KEY (StudentID, CourseCode),
    FOREIGN KEY (StudentID) REFERENCES STUDENT(StudentID) ON DELETE CASCADE,
    FOREIGN KEY (CourseCode) REFERENCES COURSE(CourseCode) ON DELETE RESTRICT
);

-- 6. Centralized Question Bank Table
CREATE TABLE QUESTION_BANK (
    QuestionID VARCHAR(15) PRIMARY KEY,
    Text TEXT NOT NULL,
    Type VARCHAR(20) NOT NULL CHECK (Type IN ('MCQ', 'Coding', 'Essay', 'Grammar')),
    Difficulty VARCHAR(15) NOT NULL CHECK (Difficulty IN ('Easy', 'Medium', 'Hard')),
    Marks DECIMAL(4,1) NOT NULL CHECK (Marks > 0),
    InstructorID VARCHAR(15) NOT NULL,
    FOREIGN KEY (InstructorID) REFERENCES INSTRUCTOR(InstructorID) ON DELETE RESTRICT
);

-- 7. Assessment Test Blueprint Table
CREATE TABLE TEST (
    TestID VARCHAR(15) PRIMARY KEY,
    Title VARCHAR(120) NOT NULL,
    Duration INT NOT NULL CHECK (Duration > 0),
    TotalMarks DECIMAL(5,1) NOT NULL CHECK (TotalMarks > 0),
    PassingMarks DECIMAL(5,1) NOT NULL CHECK (PassingMarks >= 0),
    InstructorID VARCHAR(15) NOT NULL,
    CONSTRAINT chk_test_passing_marks CHECK (PassingMarks <= TotalMarks),
    FOREIGN KEY (InstructorID) REFERENCES INSTRUCTOR(InstructorID) ON DELETE RESTRICT
);

-- 8. Test Question Inclusions (M:N Associative Table)
CREATE TABLE TEST_QUESTION (
    TestID VARCHAR(15) NOT NULL,
    QuestionID VARCHAR(15) NOT NULL,
    QuestionOrder INT NOT NULL CHECK (QuestionOrder > 0),
    WeightageMarks DECIMAL(4,1) NOT NULL CHECK (WeightageMarks > 0),
    PRIMARY KEY (TestID, QuestionID),
    UNIQUE (TestID, QuestionOrder),
    FOREIGN KEY (TestID) REFERENCES TEST(TestID) ON DELETE CASCADE,
    FOREIGN KEY (QuestionID) REFERENCES QUESTION_BANK(QuestionID) ON DELETE RESTRICT
);

-- 9. Examination Scheduling Slot Table
CREATE TABLE TEST_SCHEDULE (
    ScheduleID VARCHAR(15) PRIMARY KEY,
    TestID VARCHAR(15) NOT NULL,
    StartDateTime DATETIME NOT NULL,
    EndDateTime DATETIME NOT NULL,
    AccessCode VARCHAR(20) NOT NULL,
    MaxAttempts INT NOT NULL DEFAULT 1 CHECK (MaxAttempts >= 1),
    FOREIGN KEY (TestID) REFERENCES TEST(TestID) ON DELETE RESTRICT
);

-- 10. Student Schedule Eligibility Roster Table
CREATE TABLE SCHEDULE_STUDENT_ELIGIBILITY (
    ScheduleID VARCHAR(15) NOT NULL,
    StudentID VARCHAR(15) NOT NULL,
    EligibilityStatus VARCHAR(20) NOT NULL DEFAULT 'Eligible' CHECK (EligibilityStatus IN ('Eligible', 'Exempted', 'Revoked')),
    PRIMARY KEY (ScheduleID, StudentID),
    FOREIGN KEY (ScheduleID) REFERENCES TEST_SCHEDULE(ScheduleID) ON DELETE CASCADE,
    FOREIGN KEY (StudentID) REFERENCES STUDENT(StudentID) ON DELETE CASCADE
);

-- 11. Student Test Attempt Session Table
CREATE TABLE TEST_ATTEMPT (
    AttemptID VARCHAR(20) PRIMARY KEY,
    ScheduleID VARCHAR(15) NOT NULL,
    StudentID VARCHAR(15) NOT NULL,
    StartTimestamp DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    EndTimestamp DATETIME,
    Status VARCHAR(20) NOT NULL DEFAULT 'In-Progress' CHECK (Status IN ('In-Progress', 'Submitted', 'Auto-Terminated')),
    TotalScore DECIMAL(5,1) NOT NULL DEFAULT 0.0 CHECK (TotalScore >= 0),
    FOREIGN KEY (ScheduleID) REFERENCES TEST_SCHEDULE(ScheduleID) ON DELETE RESTRICT,
    FOREIGN KEY (StudentID) REFERENCES STUDENT(StudentID) ON DELETE RESTRICT
);

-- 12. Student Question Response Table (Weak Entity Relation)
CREATE TABLE RESPONSE (
    AttemptID VARCHAR(20) NOT NULL,
    QuestionID VARCHAR(15) NOT NULL,
    AnswerText TEXT,
    Marks DECIMAL(4,1) NOT NULL DEFAULT 0.0 CHECK (Marks >= 0),
    EvaluationStatus VARCHAR(20) NOT NULL DEFAULT 'Pending' CHECK (EvaluationStatus IN ('Pending', 'Graded')),
    EvaluationTime DATETIME,
    PRIMARY KEY (AttemptID, QuestionID),
    FOREIGN KEY (AttemptID) REFERENCES TEST_ATTEMPT(AttemptID) ON DELETE CASCADE,
    FOREIGN KEY (QuestionID) REFERENCES QUESTION_BANK(QuestionID) ON DELETE RESTRICT
);

-- 13. Proctoring Anomaly Audit Log Table
CREATE TABLE PROCTOR_AUDIT (
    AuditID VARCHAR(20) PRIMARY KEY,
    AttemptID VARCHAR(20) NOT NULL,
    Timestamp DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    EventType VARCHAR(30) NOT NULL CHECK (EventType IN ('TabSwitch', 'Disconnect', 'WindowChange', 'MultipleFaces', 'NoFaceDetected')),
    SeverityLevel VARCHAR(15) NOT NULL CHECK (SeverityLevel IN ('Low', 'Medium', 'Critical')),
    FOREIGN KEY (AttemptID) REFERENCES TEST_ATTEMPT(AttemptID) ON DELETE CASCADE
);

-- 14. Subjective Evaluation & Feedback Log Table
CREATE TABLE EVALUATION_LOG (
    LogID VARCHAR(20) PRIMARY KEY,
    AttemptID VARCHAR(20) NOT NULL,
    QuestionID VARCHAR(15) NOT NULL,
    EvaluatorID VARCHAR(15) NOT NULL,
    EvaluationDate DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    MarksAssigned DECIMAL(4,1) NOT NULL CHECK (MarksAssigned >= 0),
    Comments TEXT,
    FOREIGN KEY (AttemptID, QuestionID) REFERENCES RESPONSE(AttemptID, QuestionID) ON DELETE CASCADE,
    FOREIGN KEY (EvaluatorID) REFERENCES INSTRUCTOR(InstructorID) ON DELETE RESTRICT
);

-- ============================================================================
-- 2. DML: INSERT SAMPLE RECORDS
-- ============================================================================

-- 1. Student Profiles
INSERT INTO STUDENT VALUES ('2510993635', 'Shivansh', 'Mittal', 'shivansh@university.edu', 2025);
INSERT INTO STUDENT VALUES ('2510993636', 'Aarav', 'Sharma', 'aarav.s@university.edu', 2025);
INSERT INTO STUDENT VALUES ('2510993637', 'Diya', 'Kapoor', 'diya.k@university.edu', 2025);
INSERT INTO STUDENT VALUES ('2510993638', 'Rohan', 'Verma', 'rohan.v@university.edu', 2024);

-- 2. Decomposed Multivalued Phone Numbers
INSERT INTO STUDENT_PHONE VALUES ('2510993635', '+91-9876543210');
INSERT INTO STUDENT_PHONE VALUES ('2510993635', '+91-9812345678');
INSERT INTO STUDENT_PHONE VALUES ('2510993636', '+91-9988776655');
INSERT INTO STUDENT_PHONE VALUES ('2510993637', '+91-9123456780');

-- 3. Faculty Instructors
INSERT INTO INSTRUCTOR VALUES ('INS-101', 'Dr. Rajesh Khanna', 'rajesh.k@university.edu', 'Computer Science & Engineering', 'Professor');
INSERT INTO INSTRUCTOR VALUES ('INS-102', 'Prof. Sunita Rao', 'sunita.r@university.edu', 'Computer Science & Engineering', 'Associate Professor');
INSERT INTO INSTRUCTOR VALUES ('INS-103', 'Dr. Arvind Mehra', 'arvind.m@university.edu', 'Artificial Intelligence & ML', 'Assistant Professor');

-- 4. Course Catalog
INSERT INTO COURSE VALUES ('CS301', 'Database Management Systems', 4, 'CSE', 'Relational models, SQL, normalization, and database architecture.', 'INS-101');
INSERT INTO COURSE VALUES ('AIML204', 'Machine Learning Foundations', 4, 'AI & ML', 'Supervised and unsupervised statistical learning algorithms.', 'INS-103');
INSERT INTO COURSE VALUES ('CS202', 'Data Structures & Algorithms', 4, 'CSE', 'Linear and non-linear data structures, trees, graphs, analysis.', 'INS-102');

-- 5. Student Course Enrollments
INSERT INTO ENROLLMENT VALUES ('2510993635', 'CS301', '2025-08-01', 'Active');
INSERT INTO ENROLLMENT VALUES ('2510993635', 'AIML204', '2025-08-01', 'Active');
INSERT INTO ENROLLMENT VALUES ('2510993636', 'CS301', '2025-08-01', 'Active');
INSERT INTO ENROLLMENT VALUES ('2510993637', 'CS301', '2025-08-01', 'Active');
INSERT INTO ENROLLMENT VALUES ('2510993638', 'CS202', '2024-08-01', 'Completed');

-- 6. Question Repository Bank
INSERT INTO QUESTION_BANK VALUES ('Q-101', 'Define 3NF and explain how transitive dependencies are eliminated.', 'Essay', 'Medium', 10.0, 'INS-101');
INSERT INTO QUESTION_BANK VALUES ('Q-102', 'Which normal form eliminates all anomalies based on functional dependencies? A) 1NF B) 2NF C) 3NF D) BCNF', 'MCQ', 'Easy', 2.0, 'INS-101');
INSERT INTO QUESTION_BANK VALUES ('Q-103', 'Write a SQL query to find the 2nd highest salary from an Employee table.', 'Coding', 'Medium', 5.0, 'INS-101');

-- 7. Assessment Test Blueprint
INSERT INTO TEST VALUES ('TEST-CS301-M1', 'DBMS Midterm Evaluation', 90, 50.0, 20.0, 'INS-101');

-- 8. Test Question Inclusions
INSERT INTO TEST_QUESTION VALUES ('TEST-CS301-M1', 'Q-101', 1, 10.0);
INSERT INTO TEST_QUESTION VALUES ('TEST-CS301-M1', 'Q-102', 2, 2.0);
INSERT INTO TEST_QUESTION VALUES ('TEST-CS301-M1', 'Q-103', 3, 5.0);

-- 9. Examination Scheduling
INSERT INTO TEST_SCHEDULE VALUES ('SCH-2026-01', 'TEST-CS301-M1', '2026-10-16 10:00:00', '2026-10-16 12:00:00', 'DBMS2026', 1);

-- 10. Schedule Eligibility
INSERT INTO SCHEDULE_STUDENT_ELIGIBILITY VALUES ('SCH-2026-01', '2510993635', 'Eligible');
INSERT INTO SCHEDULE_STUDENT_ELIGIBILITY VALUES ('SCH-2026-01', '2510993636', 'Eligible');

-- 11. Student Test Attempt Sessions
INSERT INTO TEST_ATTEMPT VALUES ('ATT-20261016-01', 'SCH-2026-01', '2510993635', '2026-10-16 10:02:15', '2026-10-16 11:25:40', 'Submitted', 16.0);
INSERT INTO TEST_ATTEMPT VALUES ('ATT-20261016-02', 'SCH-2026-01', '2510993636', '2026-10-16 10:05:00', '2026-10-16 11:30:10', 'Submitted', 14.0);

-- 12. Student Question Responses
INSERT INTO RESPONSE VALUES ('ATT-20261016-01', 'Q-101', 'A relation is in 3NF if for every FD X->Y, X is a superkey or Y is prime. Transitive FDs are removed by decomposing R into R1(X, Y) and R2(R - Y).', 9.0, 'Graded', '2026-10-16 16:30:00');
INSERT INTO RESPONSE VALUES ('ATT-20261016-01', 'Q-102', 'D', 2.0, 'Graded', '2026-10-16 11:25:40');
INSERT INTO RESPONSE VALUES ('ATT-20261016-01', 'Q-103', 'SELECT MAX(Salary) FROM Employee WHERE Salary < (SELECT MAX(Salary) FROM Employee);', 5.0, 'Graded', '2026-10-16 16:32:00');

-- 13. Proctoring Anomaly Audit Logs
INSERT INTO PROCTOR_AUDIT VALUES ('AUD-1001', 'ATT-20261016-01', '2026-10-16 10:45:10', 'TabSwitch', 'Low');
INSERT INTO PROCTOR_AUDIT VALUES ('AUD-1002', 'ATT-20261016-01', '2026-10-16 11:10:22', 'WindowChange', 'Medium');

-- 14. Subjective Evaluation & Feedback Logs
INSERT INTO EVALUATION_LOG VALUES ('EVLOG-501', 'ATT-20261016-01', 'Q-101', 'INS-101', '2026-10-16 16:30:00', 9.0, 'Accurate 3NF definition and decomposition procedure.');
INSERT INTO EVALUATION_LOG VALUES ('EVLOG-502', 'ATT-20261016-01', 'Q-103', 'INS-101', '2026-10-16 16:32:00', 5.0, 'Correct SQL subquery logic.');

-- ============================================================================
-- 3. VERIFICATION QUERIES (MULTI-TABLE JOINS)
-- ============================================================================

-- Query 1: Student Examination Scorecard with Course & Schedule Details
SELECT 
    a.AttemptID,
    s.StudentID,
    CONCAT(s.FirstName, ' ', s.LastName) AS StudentName,
    t.Title AS TestTitle,
    sch.ScheduleID,
    a.Status AS AttemptStatus,
    a.TotalScore,
    t.TotalMarks,
    t.PassingMarks,
    CASE WHEN a.TotalScore >= t.PassingMarks THEN 'PASS' ELSE 'FAIL' END AS Result
FROM TEST_ATTEMPT a
JOIN STUDENT s ON a.StudentID = s.StudentID
JOIN TEST_SCHEDULE sch ON a.ScheduleID = sch.ScheduleID
JOIN TEST t ON sch.TestID = t.TestID;

-- Query 2: Detailed Response Analysis with Evaluation Logs & Evaluator Name
SELECT 
    r.AttemptID,
    r.QuestionID,
    q.Type AS QuestionType,
    q.Difficulty,
    r.AnswerText,
    r.Marks AS MarksAwarded,
    r.EvaluationStatus,
    e.Comments AS FacultyRemarks,
    i.FullName AS EvaluatorName
FROM RESPONSE r
JOIN QUESTION_BANK q ON r.QuestionID = q.QuestionID
LEFT JOIN EVALUATION_LOG e ON r.AttemptID = e.AttemptID AND r.QuestionID = e.QuestionID
LEFT JOIN INSTRUCTOR i ON e.EvaluatorID = i.InstructorID
WHERE r.AttemptID = 'ATT-20261016-01';

-- Query 3: Proctoring Anomaly Audit Summary with Student Identity
SELECT 
    p.AuditID,
    p.AttemptID,
    s.StudentID,
    CONCAT(s.FirstName, ' ', s.LastName) AS StudentName,
    p.EventType,
    p.SeverityLevel,
    p.Timestamp
FROM PROCTOR_AUDIT p
JOIN TEST_ATTEMPT a ON p.AttemptID = a.AttemptID
JOIN STUDENT s ON a.StudentID = s.StudentID;

-- Query 4: Faculty Course Workload & Total Enrolled Student Count
SELECT 
    c.CourseCode,
    c.Title AS CourseTitle,
    c.Credits,
    i.FullName AS InstructorName,
    COUNT(e.StudentID) AS TotalEnrolledStudents
FROM COURSE c
JOIN INSTRUCTOR i ON c.InstructorID = i.InstructorID
LEFT JOIN ENROLLMENT e ON c.CourseCode = e.CourseCode
GROUP BY c.CourseCode, c.Title, c.Credits, i.FullName;
