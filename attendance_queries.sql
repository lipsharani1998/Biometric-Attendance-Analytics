-- ============================================================
-- BIOMETRIC ATTENDANCE ANALYTICS SYSTEM
-- Real-world SQL queries for employee & student attendance
-- tracking integrated from biometric machines
-- Tools: PostgreSQL / MySQL
-- ============================================================


-- ============================================================
-- TABLE STRUCTURE (for reference)
-- ============================================================

/*
employees (
    emp_id          INT PRIMARY KEY,
    emp_name        VARCHAR(100),
    department      VARCHAR(100),
    designation     VARCHAR(100),
    shift_start     TIME,         -- e.g. 09:00:00
    monthly_salary  DECIMAL(10,2),
    join_date       DATE,
    location        VARCHAR(100)
)

attendance_logs (
    log_id          INT PRIMARY KEY,
    emp_id          INT,
    log_date        DATE,
    check_in        TIME,
    check_out       TIME,
    status          VARCHAR(20)   -- 'Present', 'Absent', 'Late', 'Half Day'
)

departments (
    dept_id         INT PRIMARY KEY,
    dept_name       VARCHAR(100),
    location        VARCHAR(100)
)

students (
    student_id      INT PRIMARY KEY,
    student_name    VARCHAR(100),
    course          VARCHAR(100),
    section         VARCHAR(20),
    department      VARCHAR(100)
)

student_attendance (
    att_id          INT PRIMARY KEY,
    student_id      INT,
    att_date        DATE,
    check_in        TIME,
    status          VARCHAR(20)   -- 'Present', 'Absent', 'Late'
)
*/


-- ============================================================
-- SECTION 1: DAILY ATTENDANCE REPORTS
-- ============================================================

-- 1. Today's attendance status for all employees
SELECT
    e.emp_id,
    e.emp_name,
    e.department,
    e.designation,
    COALESCE(a.check_in::TEXT, 'Not Checked In')  AS check_in_time,
    COALESCE(a.check_out::TEXT, 'Not Checked Out') AS check_out_time,
    CASE
        WHEN a.log_id IS NULL THEN 'Absent'
        WHEN a.check_in > e.shift_start + INTERVAL '15 minutes' THEN 'Late'
        ELSE 'Present'
    END AS attendance_status
FROM employees e
LEFT JOIN attendance_logs a
    ON e.emp_id = a.emp_id
    AND a.log_date = CURRENT_DATE
ORDER BY e.department, e.emp_name;


-- 2. Present vs Absent count by department — today
SELECT
    e.department,
    COUNT(e.emp_id)                                          AS total_employees,
    COUNT(a.log_id)                                          AS present_count,
    COUNT(e.emp_id) - COUNT(a.log_id)                        AS absent_count,
    ROUND(COUNT(a.log_id) * 100.0 / COUNT(e.emp_id), 2)     AS attendance_percentage
FROM employees e
LEFT JOIN attendance_logs a
    ON e.emp_id = a.emp_id
    AND a.log_date = CURRENT_DATE
GROUP BY e.department
ORDER BY attendance_percentage DESC;


-- 3. Late arrivals today (checked in more than 15 mins after shift start)
SELECT
    e.emp_id,
    e.emp_name,
    e.department,
    e.shift_start,
    a.check_in,
    EXTRACT(EPOCH FROM (a.check_in - e.shift_start)) / 60 AS late_by_minutes
FROM employees e
JOIN attendance_logs a
    ON e.emp_id = a.emp_id
    AND a.log_date = CURRENT_DATE
WHERE a.check_in > e.shift_start + INTERVAL '15 minutes'
ORDER BY late_by_minutes DESC;


-- 4. Employees absent today
SELECT
    e.emp_id,
    e.emp_name,
    e.department,
    e.designation
FROM employees e
LEFT JOIN attendance_logs a
    ON e.emp_id = a.emp_id
    AND a.log_date = CURRENT_DATE
WHERE a.log_id IS NULL
ORDER BY e.department, e.emp_name;


-- ============================================================
-- SECTION 2: MONTHLY ATTENDANCE REPORTS
-- ============================================================

-- 5. Monthly attendance summary per employee (current month)
SELECT
    e.emp_id,
    e.emp_name,
    e.department,
    COUNT(CASE WHEN a.status = 'Present' THEN 1 END)    AS present_days,
    COUNT(CASE WHEN a.status = 'Absent'  THEN 1 END)    AS absent_days,
    COUNT(CASE WHEN a.status = 'Late'    THEN 1 END)    AS late_days,
    COUNT(CASE WHEN a.status = 'Half Day' THEN 1 END)   AS half_days,
    ROUND(
        COUNT(CASE WHEN a.status = 'Present' THEN 1 END) * 100.0
        / NULLIF(COUNT(a.log_id), 0), 2
    )                                                    AS attendance_pct
FROM employees e
LEFT JOIN attendance_logs a
    ON e.emp_id = a.emp_id
    AND EXTRACT(MONTH FROM a.log_date) = EXTRACT(MONTH FROM CURRENT_DATE)
    AND EXTRACT(YEAR  FROM a.log_date) = EXTRACT(YEAR  FROM CURRENT_DATE)
GROUP BY e.emp_id, e.emp_name, e.department
ORDER BY e.department, attendance_pct DESC;


-- 6. Employees with more than 3 late arrivals this month
SELECT
    e.emp_id,
    e.emp_name,
    e.department,
    COUNT(*) AS late_count
FROM employees e
JOIN attendance_logs a ON e.emp_id = a.emp_id
WHERE
    a.check_in > e.shift_start + INTERVAL '15 minutes'
    AND EXTRACT(MONTH FROM a.log_date) = EXTRACT(MONTH FROM CURRENT_DATE)
    AND EXTRACT(YEAR  FROM a.log_date) = EXTRACT(YEAR  FROM CURRENT_DATE)
GROUP BY e.emp_id, e.emp_name, e.department
HAVING COUNT(*) > 3
ORDER BY late_count DESC;


-- 7. Employees with attendance below 75% this month (at risk)
WITH monthly_summary AS (
    SELECT
        e.emp_id,
        e.emp_name,
        e.department,
        COUNT(DISTINCT a.log_date)                          AS present_days,
        (SELECT COUNT(DISTINCT log_date)
         FROM attendance_logs
         WHERE EXTRACT(MONTH FROM log_date) = EXTRACT(MONTH FROM CURRENT_DATE)
           AND EXTRACT(YEAR  FROM log_date) = EXTRACT(YEAR  FROM CURRENT_DATE)
        )                                                   AS working_days
    FROM employees e
    LEFT JOIN attendance_logs a
        ON e.emp_id = a.emp_id
        AND EXTRACT(MONTH FROM a.log_date) = EXTRACT(MONTH FROM CURRENT_DATE)
        AND EXTRACT(YEAR  FROM a.log_date) = EXTRACT(YEAR  FROM CURRENT_DATE)
    GROUP BY e.emp_id, e.emp_name, e.department
)
SELECT
    emp_id,
    emp_name,
    department,
    present_days,
    working_days,
    ROUND(present_days * 100.0 / NULLIF(working_days, 0), 2) AS attendance_pct
FROM monthly_summary
WHERE ROUND(present_days * 100.0 / NULLIF(working_days, 0), 2) < 75
ORDER BY attendance_pct ASC;


-- ============================================================
-- SECTION 3: SALARY CALCULATION BASED ON ATTENDANCE
-- ============================================================

-- 8. Monthly salary calculation per employee based on present days
WITH attendance_summary AS (
    SELECT
        emp_id,
        COUNT(CASE WHEN status = 'Present' THEN 1 END)             AS present_days,
        COUNT(CASE WHEN status = 'Half Day' THEN 1 END)            AS half_days,
        COUNT(DISTINCT DATE_TRUNC('month', log_date))              AS month_count
    FROM attendance_logs
    WHERE
        EXTRACT(MONTH FROM log_date) = EXTRACT(MONTH FROM CURRENT_DATE)
        AND EXTRACT(YEAR FROM log_date)  = EXTRACT(YEAR  FROM CURRENT_DATE)
    GROUP BY emp_id
),
working_days AS (
    SELECT COUNT(DISTINCT log_date) AS total_working_days
    FROM attendance_logs
    WHERE
        EXTRACT(MONTH FROM log_date) = EXTRACT(MONTH FROM CURRENT_DATE)
        AND EXTRACT(YEAR FROM log_date)  = EXTRACT(YEAR  FROM CURRENT_DATE)
)
SELECT
    e.emp_id,
    e.emp_name,
    e.department,
    e.monthly_salary                                                  AS gross_salary,
    wd.total_working_days,
    COALESCE(a.present_days, 0)                                       AS present_days,
    COALESCE(a.half_days, 0)                                          AS half_days,
    ROUND(
        (e.monthly_salary / NULLIF(wd.total_working_days, 0))
        * (COALESCE(a.present_days, 0) + COALESCE(a.half_days, 0) * 0.5),
        2
    )                                                                 AS payable_salary,
    ROUND(
        e.monthly_salary - (
            (e.monthly_salary / NULLIF(wd.total_working_days, 0))
            * (COALESCE(a.present_days, 0) + COALESCE(a.half_days, 0) * 0.5)
        ),
        2
    )                                                                 AS deduction_amount
FROM employees e
CROSS JOIN working_days wd
LEFT JOIN attendance_summary a ON e.emp_id = a.emp_id
ORDER BY e.department, e.emp_name;


-- 9. Department-wise total salary payout this month
WITH attendance_summary AS (
    SELECT
        emp_id,
        COUNT(CASE WHEN status = 'Present'  THEN 1 END)   AS present_days,
        COUNT(CASE WHEN status = 'Half Day' THEN 1 END)   AS half_days
    FROM attendance_logs
    WHERE
        EXTRACT(MONTH FROM log_date) = EXTRACT(MONTH FROM CURRENT_DATE)
        AND EXTRACT(YEAR  FROM log_date) = EXTRACT(YEAR  FROM CURRENT_DATE)
    GROUP BY emp_id
),
working_days AS (
    SELECT COUNT(DISTINCT log_date) AS total_working_days
    FROM attendance_logs
    WHERE
        EXTRACT(MONTH FROM log_date) = EXTRACT(MONTH FROM CURRENT_DATE)
        AND EXTRACT(YEAR  FROM log_date) = EXTRACT(YEAR  FROM CURRENT_DATE)
)
SELECT
    e.department,
    COUNT(e.emp_id)                AS total_employees,
    ROUND(SUM(
        (e.monthly_salary / NULLIF(wd.total_working_days, 0))
        * (COALESCE(a.present_days, 0) + COALESCE(a.half_days, 0) * 0.5)
    ), 2)                          AS total_payable_salary,
    ROUND(SUM(e.monthly_salary), 2) AS total_gross_salary,
    ROUND(SUM(
        e.monthly_salary - (
            (e.monthly_salary / NULLIF(wd.total_working_days, 0))
            * (COALESCE(a.present_days, 0) + COALESCE(a.half_days, 0) * 0.5)
        )
    ), 2)                          AS total_deductions
FROM employees e
CROSS JOIN working_days wd
LEFT JOIN attendance_summary a ON e.emp_id = a.emp_id
GROUP BY e.department
ORDER BY total_payable_salary DESC;


-- ============================================================
-- SECTION 4: STUDENT ATTENDANCE REPORTS
-- ============================================================

-- 10. Today's student attendance by course and section
SELECT
    s.course,
    s.section,
    COUNT(s.student_id)                                         AS total_students,
    COUNT(sa.att_id)                                            AS present_count,
    COUNT(s.student_id) - COUNT(sa.att_id)                     AS absent_count,
    ROUND(COUNT(sa.att_id) * 100.0 / COUNT(s.student_id), 2)   AS attendance_pct
FROM students s
LEFT JOIN student_attendance sa
    ON s.student_id = sa.student_id
    AND sa.att_date = CURRENT_DATE
GROUP BY s.course, s.section
ORDER BY s.course, s.section;


-- 11. Students absent today with contact details
SELECT
    s.student_id,
    s.student_name,
    s.course,
    s.section,
    s.department
FROM students s
LEFT JOIN student_attendance sa
    ON s.student_id = sa.student_id
    AND sa.att_date = CURRENT_DATE
WHERE sa.att_id IS NULL
ORDER BY s.course, s.student_name;


-- 12. Monthly student attendance summary
SELECT
    s.student_id,
    s.student_name,
    s.course,
    s.section,
    COUNT(CASE WHEN sa.status = 'Present' THEN 1 END)   AS present_days,
    COUNT(CASE WHEN sa.status = 'Absent'  THEN 1 END)   AS absent_days,
    COUNT(CASE WHEN sa.status = 'Late'    THEN 1 END)   AS late_days,
    ROUND(
        COUNT(CASE WHEN sa.status = 'Present' THEN 1 END) * 100.0
        / NULLIF(COUNT(sa.att_id), 0), 2
    )                                                    AS attendance_pct
FROM students s
LEFT JOIN student_attendance sa
    ON s.student_id = sa.student_id
    AND EXTRACT(MONTH FROM sa.att_date) = EXTRACT(MONTH FROM CURRENT_DATE)
    AND EXTRACT(YEAR  FROM sa.att_date) = EXTRACT(YEAR  FROM CURRENT_DATE)
GROUP BY s.student_id, s.student_name, s.course, s.section
ORDER BY s.course, attendance_pct ASC;


-- 13. Students below 75% attendance this month (defaulter list)
SELECT
    s.student_id,
    s.student_name,
    s.course,
    s.section,
    COUNT(CASE WHEN sa.status = 'Present' THEN 1 END)   AS present_days,
    ROUND(
        COUNT(CASE WHEN sa.status = 'Present' THEN 1 END) * 100.0
        / NULLIF(COUNT(sa.att_id), 0), 2
    )                                                    AS attendance_pct
FROM students s
LEFT JOIN student_attendance sa
    ON s.student_id = sa.student_id
    AND EXTRACT(MONTH FROM sa.att_date) = EXTRACT(MONTH FROM CURRENT_DATE)
    AND EXTRACT(YEAR  FROM sa.att_date) = EXTRACT(YEAR  FROM CURRENT_DATE)
GROUP BY s.student_id, s.student_name, s.course, s.section
HAVING ROUND(
    COUNT(CASE WHEN sa.status = 'Present' THEN 1 END) * 100.0
    / NULLIF(COUNT(sa.att_id), 0), 2
) < 75
ORDER BY attendance_pct ASC;


-- ============================================================
-- SECTION 5: TREND & LOCATION ANALYSIS
-- ============================================================

-- 14. Weekly attendance trend for current month
SELECT
    DATE_TRUNC('week', a.log_date)                              AS week_start,
    e.department,
    COUNT(CASE WHEN a.status = 'Present' THEN 1 END)           AS present_count,
    COUNT(CASE WHEN a.status = 'Absent'  THEN 1 END)           AS absent_count,
    COUNT(CASE WHEN a.status = 'Late'    THEN 1 END)           AS late_count,
    ROUND(
        COUNT(CASE WHEN a.status = 'Present' THEN 1 END) * 100.0
        / NULLIF(COUNT(a.log_id), 0), 2
    )                                                           AS weekly_attendance_pct
FROM attendance_logs a
JOIN employees e ON a.emp_id = e.emp_id
WHERE
    EXTRACT(MONTH FROM a.log_date) = EXTRACT(MONTH FROM CURRENT_DATE)
    AND EXTRACT(YEAR FROM a.log_date)  = EXTRACT(YEAR  FROM CURRENT_DATE)
GROUP BY DATE_TRUNC('week', a.log_date), e.department
ORDER BY week_start, e.department;


-- 15. Location-wise attendance summary today
SELECT
    e.location,
    COUNT(DISTINCT e.emp_id)                                    AS total_employees,
    COUNT(DISTINCT a.emp_id)                                    AS present_count,
    COUNT(DISTINCT e.emp_id) - COUNT(DISTINCT a.emp_id)        AS absent_count,
    ROUND(
        COUNT(DISTINCT a.emp_id) * 100.0
        / NULLIF(COUNT(DISTINCT e.emp_id), 0), 2
    )                                                           AS attendance_pct
FROM employees e
LEFT JOIN attendance_logs a
    ON e.emp_id = a.emp_id
    AND a.log_date = CURRENT_DATE
GROUP BY e.location
ORDER BY attendance_pct DESC;
