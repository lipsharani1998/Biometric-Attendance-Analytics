# Biometric Attendance Analytics System

## Project Overview

A real-world data analytics system built to manage and report on employee and student attendance data fetched from biometric machines. The system integrates raw machine data into a structured SQL database and generates operational reports used for daily monitoring, monthly reviews, and salary processing.

This project was developed as part of an education management platform serving institutional clients.

---

## Business Problem

Organizations with 20+ locations needed a reliable way to:
- Track daily employee and student attendance from biometric devices
- Identify late arrivals and absenteeism patterns automatically
- Generate monthly attendance reports for HR and management
- Calculate accurate employee salaries based on actual attendance
- Maintain a student defaulter list for courses with attendance requirements

Manual processes were time-consuming and error-prone. This system automated the entire reporting workflow.

---

## How It Works

```
Biometric Machine → Raw Data Export → ETL Process → SQL Database → Reports & Dashboards
```

1. Biometric machines record check-in and check-out timestamps per employee/student
2. Raw data is extracted and loaded into the `attendance_logs` / `student_attendance` tables
3. SQL queries process the data into structured reports
4. Power BI dashboards visualize trends for management

---

## Database Schema

| Table | Description |
|-------|-------------|
| `employees` | Employee master data — name, department, shift, salary |
| `attendance_logs` | Daily check-in/check-out records per employee |
| `students` | Student master data — name, course, section |
| `student_attendance` | Daily attendance records per student |
| `departments` | Department and location reference data |

---

## SQL Reports Included

### Employee Attendance
| Query | Description |
|-------|-------------|
| Daily attendance status | Present / Absent / Late for all employees today |
| Department-wise summary | Present %, absent count by department |
| Late arrivals report | Employees who checked in after shift start |
| Absent employees list | Who is missing today |

### Monthly Reports
| Query | Description |
|-------|-------------|
| Monthly attendance summary | Present days, absent days, late count per employee |
| Late arrival frequency | Employees with 3+ late arrivals in a month |
| Low attendance alert | Employees below 75% attendance threshold |

### Salary Processing
| Query | Description |
|-------|-------------|
| Individual salary calculation | Payable salary = (salary / working days) × present days |
| Department payroll summary | Total payout and deductions per department |

### Student Reports
| Query | Description |
|-------|-------------|
| Course-wise daily attendance | Present % per course and section |
| Absent students today | Daily defaulter list |
| Monthly student summary | Attendance % per student for the month |
| Defaulter list | Students below 75% monthly attendance |

### Trend Analysis
| Query | Description |
|-------|-------------|
| Weekly attendance trend | Week-by-week attendance pattern by department |
| Location-wise summary | Attendance across all office/campus locations |

---

## Tools & Technologies

- **Database:** PostgreSQL, MySQL
- **Query Language:** SQL (complex joins, CTEs, window functions, aggregations)
- **Visualization:** Power BI (dashboards built on top of these queries)
- **ETL:** Data extracted from biometric machines, validated and loaded into structured tables

---

## Key Outcomes

- Automated daily and monthly attendance reporting, replacing manual tracking processes
- Salary calculations became accurate and auditable — directly tied to attendance data
- Management could monitor attendance across all locations from a single Power BI dashboard
- Student defaulter lists generated automatically instead of manually reviewed registers

---

## Files

```
biometric_attendance/
│
├── attendance_queries.sql     # All SQL queries for reports and salary calculation
└── README.md                  # Project documentation
```
