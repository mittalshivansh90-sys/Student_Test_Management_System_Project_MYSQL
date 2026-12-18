-- ============================================================================
-- STUDENT TEST MANAGEMENT SYSTEM (STMS)
-- Phase 4: Applied Stored Programs in MySQL
-- Student: Shivansh (Roll No.: 2510993635) | B.E. CSE (AI & ML)
-- ============================================================================
-- PREREQUISITE: Run phase3_stms_normalized_schema_and_dml.sql first.
-- ============================================================================

USE STMS;

-- ============================================================================
-- 1. SUPPORTING TABLES (RUN ONCE)
-- ============================================================================

CREATE TABLE IF NOT EXISTS PROGRAM_ERROR_LOG (
    LogID INT AUTO_INCREMENT PRIMARY KEY,
    ProgramName VARCHAR(100),
    ErrorMessage VARCHAR(255),
    LoggedAt DATETIME DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS STUDENT_SCORE_REPORT (
    ReportID INT AUTO_INCREMENT PRIMARY KEY,
    StudentID VARCHAR(15),
    StudentName VARCHAR(120),
    AttemptCount INT,
    AverageScore DECIMAL(6,2),
    GeneratedAt DATETIME DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS ATTEMPT_AUDIT (
    AuditID INT AUTO_INCREMENT PRIMARY KEY,
    AttemptID VARCHAR(20),
    OldStatus VARCHAR(20),
    NewStatus VARCHAR(20),
    ChangedAt DATETIME DEFAULT CURRENT_TIMESTAMP
);

-- ============================================================================
-- 2. STORED PROGRAMS: CURSORS, PROCEDURES, FUNCTIONS & TRIGGERS
-- ============================================================================

DROP PROCEDURE IF EXISTS Close_Expired_Attempts;
DROP PROCEDURE IF EXISTS Generate_Student_Score_Report;
DROP PROCEDURE IF EXISTS Start_Test_Attempt;
DROP PROCEDURE IF EXISTS Grade_Student_Response;
DROP FUNCTION IF EXISTS Calculate_Attempt_Score;
DROP FUNCTION IF EXISTS Check_Pass_Status;
DROP TRIGGER IF EXISTS trg_validate_test_schedule;
DROP TRIGGER IF EXISTS trg_audit_attempt_status;

DELIMITER $$

-- 2.1. Cursor Program: Close Expired Test Attempts
CREATE PROCEDURE Close_Expired_Attempts()
BEGIN
    DECLARE v_attempt VARCHAR(20);
    DECLARE v_done BOOLEAN DEFAULT FALSE;
    DECLARE v_count INT DEFAULT 0;
    DECLARE cur CURSOR FOR
        SELECT a.AttemptID
        FROM TEST_ATTEMPT a
        JOIN TEST_SCHEDULE s ON a.ScheduleID = s.ScheduleID
        WHERE a.Status = 'In-Progress' AND s.EndDateTime < NOW();
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = TRUE;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        INSERT INTO PROGRAM_ERROR_LOG(ProgramName, ErrorMessage)
        VALUES ('Close_Expired_Attempts', 'Error while closing attempts');
    END;

    START TRANSACTION;
    OPEN cur;
    attempt_loop: LOOP
        FETCH cur INTO v_attempt;
        IF v_done THEN
            LEAVE attempt_loop;
        END IF;
        UPDATE TEST_ATTEMPT
        SET Status = 'Auto-Terminated', EndTimestamp = NOW(), TotalScore = 0
        WHERE AttemptID = v_attempt;
        SET v_count = v_count + 1;
    END LOOP;
    CLOSE cur;
    COMMIT;
    SELECT v_count AS Attempts_Closed;
END$$

-- 2.2. Cursor Program: Generate Student Score Report
CREATE PROCEDURE Generate_Student_Score_Report()
BEGIN
    DECLARE v_id VARCHAR(15);
    DECLARE v_name VARCHAR(120);
    DECLARE v_attempts INT;
    DECLARE v_avg DECIMAL(6,2);
    DECLARE v_done BOOLEAN DEFAULT FALSE;
    DECLARE cur CURSOR FOR
        SELECT s.StudentID, CONCAT(s.FirstName, ' ', s.LastName), COUNT(a.AttemptID), AVG(a.TotalScore)
        FROM STUDENT s
        JOIN TEST_ATTEMPT a ON s.StudentID = a.StudentID
        WHERE a.Status = 'Submitted'
        GROUP BY s.StudentID, s.FirstName, s.LastName;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = TRUE;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        INSERT INTO PROGRAM_ERROR_LOG(ProgramName, ErrorMessage)
        VALUES ('Generate_Student_Score_Report', 'Report generation failed');
    END;

    START TRANSACTION;
    DELETE FROM STUDENT_SCORE_REPORT;
    OPEN cur;
    report_loop: LOOP
        FETCH cur INTO v_id, v_name, v_attempts, v_avg;
        IF v_done THEN
            LEAVE report_loop;
        END IF;
        INSERT INTO STUDENT_SCORE_REPORT(StudentID, StudentName, AttemptCount, AverageScore)
        VALUES (v_id, v_name, v_attempts, v_avg);
    END LOOP;
    CLOSE cur;
    COMMIT;
END$$

-- 3.1. Stored Procedure: Start Test Attempt
CREATE PROCEDURE Start_Test_Attempt(
    IN p_attempt VARCHAR(20),
    IN p_schedule VARCHAR(15),
    IN p_student VARCHAR(15),
    OUT p_message VARCHAR(150)
)
BEGIN
    DECLARE v_eligible INT DEFAULT 0;
    DECLARE v_used INT DEFAULT 0;
    DECLARE v_max INT DEFAULT 0;
    DECLARE v_active INT DEFAULT 0;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SET p_message = 'Attempt could not be started.';
    END;

    START TRANSACTION;
    SELECT COUNT(*) INTO v_eligible
    FROM SCHEDULE_STUDENT_ELIGIBILITY
    WHERE ScheduleID = p_schedule AND StudentID = p_student AND EligibilityStatus = 'Eligible';

    SELECT MaxAttempts INTO v_max
    FROM TEST_SCHEDULE
    WHERE ScheduleID = p_schedule;

    SELECT COUNT(*) INTO v_used
    FROM TEST_ATTEMPT
    WHERE ScheduleID = p_schedule AND StudentID = p_student;

    SELECT COUNT(*) INTO v_active
    FROM TEST_SCHEDULE
    WHERE ScheduleID = p_schedule AND NOW() BETWEEN StartDateTime AND EndDateTime;

    IF v_eligible = 0 OR v_active = 0 OR v_used >= v_max THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Student is not allowed to start this attempt';
    ELSE
        INSERT INTO TEST_ATTEMPT(AttemptID, ScheduleID, StudentID, StartTimestamp, Status, TotalScore)
        VALUES (p_attempt, p_schedule, p_student, NOW(), 'In-Progress', 0);
        COMMIT;
        SET p_message = 'Test attempt started successfully.';
    END IF;
END$$

-- 3.2. Stored Procedure: Grade Student Response
CREATE PROCEDURE Grade_Student_Response(
    IN p_attempt VARCHAR(20),
    IN p_question VARCHAR(15),
    IN p_marks DECIMAL(4,1),
    IN p_evaluator VARCHAR(15),
    IN p_comment TEXT,
    OUT p_message VARCHAR(150)
)
BEGIN
    DECLARE v_exists INT DEFAULT 0;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SET p_message = 'Grading failed.';
    END;

    START TRANSACTION;
    SELECT COUNT(*) INTO v_exists
    FROM RESPONSE
    WHERE AttemptID = p_attempt AND QuestionID = p_question;

    IF v_exists = 0 OR p_marks < 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Invalid response or marks';
    ELSE
        UPDATE RESPONSE
        SET Marks = p_marks, EvaluationStatus = 'Graded', EvaluationTime = NOW()
        WHERE AttemptID = p_attempt AND QuestionID = p_question;

        INSERT INTO EVALUATION_LOG(LogID, AttemptID, QuestionID, EvaluatorID, EvaluationDate, MarksAssigned, Comments)
        VALUES (CONCAT('EV-', p_attempt, '-', p_question), p_attempt, p_question, p_evaluator, NOW(), p_marks, p_comment);

        UPDATE TEST_ATTEMPT
        SET TotalScore = (SELECT SUM(Marks) FROM RESPONSE WHERE AttemptID = p_attempt)
        WHERE AttemptID = p_attempt;

        COMMIT;
        SET p_message = 'Response graded and score updated.';
    END IF;
END$$

-- 4.1. Function: Calculate Attempt Score
CREATE FUNCTION Calculate_Attempt_Score(p_attempt VARCHAR(20))
RETURNS DECIMAL(6,1) DETERMINISTIC READS SQL DATA
BEGIN
    DECLARE v_score DECIMAL(6,1) DEFAULT NULL;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_score = NULL;
    DECLARE CONTINUE HANDLER FOR SQLEXCEPTION SET v_score = NULL;

    SELECT SUM(Marks) INTO v_score
    FROM RESPONSE
    WHERE AttemptID = p_attempt;

    RETURN COALESCE(v_score, 0);
END$$

-- 4.2. Function: Check Pass Status
CREATE FUNCTION Check_Pass_Status(p_attempt VARCHAR(20))
RETURNS VARCHAR(10) DETERMINISTIC READS SQL DATA
BEGIN
    DECLARE v_score DECIMAL(6,1) DEFAULT NULL;
    DECLARE v_pass DECIMAL(6,1) DEFAULT NULL;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_score = NULL;
    DECLARE CONTINUE HANDLER FOR SQLEXCEPTION SET v_score = NULL;

    SELECT a.TotalScore, t.PassingMarks INTO v_score, v_pass
    FROM TEST_ATTEMPT a
    JOIN TEST_SCHEDULE s ON a.ScheduleID = s.ScheduleID
    JOIN TEST t ON s.TestID = t.TestID
    WHERE a.AttemptID = p_attempt;

    IF v_score IS NULL OR v_pass IS NULL THEN
        RETURN 'NOT FOUND';
    END IF;
    IF v_score >= v_pass THEN
        RETURN 'PASS';
    END IF;
    RETURN 'FAIL';
END$$

-- 5.1. Trigger: Validate Test Schedule
CREATE TRIGGER trg_validate_test_schedule
BEFORE INSERT ON TEST_SCHEDULE
FOR EACH ROW
BEGIN
    IF NEW.EndDateTime <= NEW.StartDateTime THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'End time must be after start time';
    END IF;
    IF TIMESTAMPDIFF(MINUTE, NEW.StartDateTime, NEW.EndDateTime) < 15 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Test duration must be at least 15 minutes';
    END IF;
END$$

-- 5.2. Trigger: Audit Attempt Status Changes
CREATE TRIGGER trg_audit_attempt_status
AFTER UPDATE ON TEST_ATTEMPT
FOR EACH ROW
BEGIN
    IF OLD.Status <> NEW.Status THEN
        INSERT INTO ATTEMPT_AUDIT(AttemptID, OldStatus, NewStatus)
        VALUES (NEW.AttemptID, OLD.Status, NEW.Status);
    END IF;
END$$

DELIMITER ;

-- ============================================================================
-- 3. EXECUTION TESTS
-- ============================================================================

CALL Generate_Student_Score_Report();
SELECT StudentID, StudentName, AttemptCount, AverageScore FROM STUDENT_SCORE_REPORT;

SELECT AttemptID, Calculate_Attempt_Score(AttemptID) AS CalculatedScore
FROM TEST_ATTEMPT WHERE AttemptID = 'ATT-20261016-01';

SELECT AttemptID, TotalScore, Check_Pass_Status(AttemptID) AS Result
FROM TEST_ATTEMPT WHERE AttemptID = 'ATT-20261016-01';

CALL Close_Expired_Attempts();

-- Uncomment below to test Trigger 5.1 (expected ERROR 1644: Test duration must be at least 15 minutes):
-- INSERT INTO TEST_SCHEDULE VALUES ('SCH-2026-02', 'TEST-CS301-M1', '2026-12-20 10:00:00', '2026-12-20 10:10:00', 'DBMS10', 1);
