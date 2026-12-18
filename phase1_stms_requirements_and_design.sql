-- ============================================================================
-- STUDENT TEST MANAGEMENT SYSTEM (STMS)
-- Phase 1: Case Study, Requirement Specification & Conceptual Design
-- Student: Shivansh (Roll No.: 2510993635) | B.E. CSE (AI & ML)
-- ============================================================================
-- NOTE: Phase 1 is the conceptual design phase (no executable DDL/DML tables).
-- Run this script only to initialize the STMS database container.
-- ============================================================================

CREATE DATABASE IF NOT EXISTS STMS;
USE STMS;

/*
------------------------------------------------------------------------------
1. SYSTEM OVERVIEW
------------------------------------------------------------------------------
Comprehensive Student Test & Assessment Management System (STMS) covering:
- User Profile & Identity Management (Students, Instructors, Admins)
- Course & Batch Allocation
- Question Bank Curation (MCQ, Coding, Grammar, Essay)
- Test Creation & Scheduling
- Assessment Execution & Submission Tracking
- Evaluation & Automated Grading
- Performance Analytics & Report Generation

------------------------------------------------------------------------------
2. IDENTIFIED ENTITIES & ATTRIBUTES (10 Core Entities)
------------------------------------------------------------------------------
1.  STUDENT       : PK = StudentID | FullName (FirstName, LastName), Email,
                    EnrollmentYear, PhoneNumbers (Multivalued)
2.  INSTRUCTOR    : PK = InstructorID | FullName, Email, Department, Designation
3.  COURSE        : PK = CourseCode | Title, Credits, Department, Description
4.  QUESTION_BANK : PK = QuestionID | Text, Type (MCQ, Coding, Essay),
                    Difficulty, Marks
5.  TEST          : PK = TestID | Title, Duration, TotalMarks, PassingMarks
6.  TEST_SCHEDULE : PK = ScheduleID | StartDateTime, EndDateTime,
                    AccessCode, MaxAttempts
7.  TEST_ATTEMPT  : PK = AttemptID | StartTimestamp, EndTimestamp,
                    Status (In-Progress, Submitted, Terminated),
                    TotalScore (Derived)
8.  RESPONSE      : PK = (AttemptID, QuestionID) [Weak Entity] | AnswerText,
                    Marks, EvaluationStatus, EvaluationTime
9.  EVALUATION_LOG: PK = LogID | Date, Comments, MarksAssigned
10. PROCTOR_AUDIT : PK = AuditID | Timestamp, EventType (TabSwitch, Disconnect,
                    WindowChange), SeverityLevel

------------------------------------------------------------------------------
3. CORE RELATIONSHIPS & CARDINALITIES
------------------------------------------------------------------------------
1.  TEACHES/OWNS       (INSTRUCTOR : COURSE)       -> 1:N (Optional / Mandatory)
2.  ENROLLS_IN         (STUDENT : COURSE)          -> M:N (Mandatory / Optional)
                       Attributes: EnrollmentDate, SemesterStatus
3.  AUTHORS            (INSTRUCTOR : QUESTION_BANK)-> 1:N (Optional / Mandatory)
4.  CREATES            (INSTRUCTOR : TEST)         -> 1:N (Optional / Mandatory)
5.  CONTAINS_QUESTION  (TEST : QUESTION_BANK)      -> M:N (Mandatory / Optional)
                       Attributes: QuestionOrder, WeightageMarks
6.  HAS_SCHEDULE       (TEST : TEST_SCHEDULE)      -> 1:N (Optional / Mandatory)
7.  UNDERTAKES         (STUDENT : TEST_SCHEDULE)   -> M:N (Optional / Optional)
8.  GENERATES_ATTEMPT  (TEST_SCHEDULE : TEST_ATTEMPT)-> 1:N (Optional / Mandatory)
9.  INCLUDES_RESPONSE  (TEST_ATTEMPT : RESPONSE)   -> 1:N Weak (Mandatory / Mandatory)
10. LOGS_PROCTORING    (TEST_ATTEMPT : PROCTOR_AUDIT)-> 1:N (Optional / Mandatory)

------------------------------------------------------------------------------
4. BUSINESS RULES & SPECIAL CONSTRAINTS
------------------------------------------------------------------------------
1. Every course belongs to one instructor; instructors can teach 0 or more courses.
2. Students must be enrolled in at least one course to be active.
3. Every question in the bank has one authoring instructor.
4. Tests belong to one instructor; instructors can create multiple tests.
5. Every test needs at least one question; questions can be reused.
6. Tests require scheduling before students can attempt them.
7. Students can attempt a scheduled test up to MaxAttempts allowed.
8. Responses exist only alongside their test attempt (Weak Entity).
9. Proctoring anomalies during an active attempt are logged automatically.
10. TotalScore is derived as SUM(RESPONSE.Marks) for that attempt.
11. StartDateTime must be at least 15 minutes before EndDateTime.
12. Over 3 'Critical' tab-switches auto-terminate an attempt with score 0.
*/
