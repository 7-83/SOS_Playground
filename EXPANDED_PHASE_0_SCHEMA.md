# Expanded Phase 0 Schema - Three-Sided Data Model

## Overview
Import core data from **three perspectives**:
1. **Students** (1565 records) + their guardians
2. **Educators** (71 records) + their assignments
3. **Academic Structure** (subjects, study centres, departments)

---

## Tables to Create

### 1. **students** (Core + Expanded Fields)
```sql
students (
  -- Identity
  id UUID PRIMARY KEY,
  admission_no TEXT UNIQUE,
  full_name TEXT NOT NULL,

  -- Academic placement
  grade TEXT NOT NULL,
  section TEXT,
  study_centre_id UUID REFERENCES study_centres(id),
  house TEXT,
  roll_number TEXT,

  -- Personal
  date_of_birth DATE,
  gender TEXT,

  -- Contact
  student_email TEXT,  -- School-assigned email
  student_phone TEXT,
  residential_address JSONB,

  -- System
  smartsuite_id TEXT UNIQUE,
  created_at TIMESTAMPTZ,
  updated_at TIMESTAMPTZ
)
```

### 2. **guardians** (Unchanged)
```sql
guardians (
  id UUID PRIMARY KEY,
  user_id UUID REFERENCES auth.users(id),  -- For parent login
  full_name TEXT NOT NULL,
  email TEXT,
  phone_number TEXT,
  occupation TEXT,
  office_address JSONB,
  created_at TIMESTAMPTZ,
  updated_at TIMESTAMPTZ
)
```

### 3. **student_guardians** (Junction)
```sql
student_guardians (
  student_id UUID REFERENCES students(id),
  guardian_id UUID REFERENCES guardians(id),
  relationship guardian_relationship,  -- father/mother/emergency/other
  is_primary BOOLEAN,
  PRIMARY KEY (student_id, guardian_id)
)
```

### 4. **educators** (NEW)
```sql
educators (
  id UUID PRIMARY KEY,
  user_id UUID REFERENCES auth.users(id),  -- For Google SSO login
  full_name TEXT NOT NULL,
  email TEXT UNIQUE,  -- School email (e.g., adleen.haque@sanskritithegurukul.in)
  phone_number TEXT,
  date_of_birth DATE,
  aadhaar_number TEXT,
  emergency_contact_number TEXT,
  photo_url TEXT,

  -- System
  smartsuite_id TEXT UNIQUE,
  created_at TIMESTAMPTZ,
  updated_at TIMESTAMPTZ
)
```

### 5. **departments** (NEW)
```sql
departments (
  id UUID PRIMARY KEY,
  name TEXT NOT NULL UNIQUE,
  description TEXT,
  smartsuite_id TEXT UNIQUE,
  created_at TIMESTAMPTZ
)
```

### 6. **subjects** (NEW)
```sql
subjects (
  id UUID PRIMARY KEY,
  name TEXT NOT NULL UNIQUE,
  description TEXT,
  department_id UUID REFERENCES departments(id),
  smartsuite_id TEXT UNIQUE,
  created_at TIMESTAMPTZ
)
```

### 7. **study_centres** (NEW)
```sql
study_centres (
  id UUID PRIMARY KEY,
  name TEXT NOT NULL,  -- e.g., "SC 1", "SC 2", "Budding Hive"
  section TEXT,        -- e.g., "A", "B", "C"
  grade_level TEXT,    -- Derived from name
  smartsuite_id TEXT UNIQUE,
  created_at TIMESTAMPTZ,

  UNIQUE(name, section)
)
```

### 8. **educator_subjects** (Junction - NEW)
Many-to-many: Educators teach multiple subjects, subjects taught by multiple educators
```sql
educator_subjects (
  educator_id UUID REFERENCES educators(id),
  subject_id UUID REFERENCES subjects(id),
  PRIMARY KEY (educator_id, subject_id),
  created_at TIMESTAMPTZ
)
```

### 9. **educator_study_centres** (Junction - NEW)
Many-to-many: Educators assigned to multiple study centres (classes)
```sql
educator_study_centres (
  educator_id UUID REFERENCES educators(id),
  study_centre_id UUID REFERENCES study_centres(id),
  is_primary BOOLEAN DEFAULT false,  -- Is this their homeroom?
  PRIMARY KEY (educator_id, study_centre_id),
  created_at TIMESTAMPTZ
)
```

### 10. **student_subjects** (Junction - NEW - OPTIONAL FOR PHASE 0)
Many-to-many: Students enrolled in subjects (for higher grades with electives)
```sql
student_subjects (
  student_id UUID REFERENCES students(id),
  subject_id UUID REFERENCES subjects(id),
  PRIMARY KEY (student_id, subject_id),
  created_at TIMESTAMPTZ
)
```

---

## Data Relationships (What We're Capturing)

### Student Perspective:
- Student → Guardian (mother, father, emergency)
- Student → Study Centre (their class)
- Student → Subjects (optional, for elective-based grades)

### Educator Perspective:
- Educator → Subjects (what they teach)
- Educator → Study Centres (which classes they teach)
- Educator → Students (via study_centres and subjects)

### Academic Structure:
- Study Centre → Students (homeroom students)
- Study Centre → Educators (class teachers)
- Subject → Educators (subject teachers)
- Subject → Department (organizational hierarchy)

---

## SmartSuite Field Mapping

### Students Table (from SmartSuite `Students` app)
| Supabase Column | SmartSuite Field Slug | SmartSuite Label |
|-----------------|----------------------|------------------|
| admission_no | `autonumber` | Auto Number |
| full_name | `title` (parsed) | UID Students |
| grade | `title` (parsed) | UID Students |
| section | `s44b66d63a` | Section |
| study_centre | `sw4jpqzb` | Study Center |
| date_of_birth | `s6e17b5a48` | Date of birth |
| gender | `s41be72ed7` | Gender |
| student_email | `s252c95895` | Student Email ID |
| student_phone | `sdd49f9ade` | Student's Phone Number |
| house | `s3ca376a8f` | House \| 2025-26 |
| roll_number | `s71c3d63b0` | Roll Number |
| residential_address | `s978f80f63` | Residential Address |

### Guardians (from Students table)
| Guardian Type | Name Field | Email Field | Phone Field |
|--------------|------------|-------------|-------------|
| Father | `s841d60e39` | `sd1f616dc5` | `s7efb149b7` |
| Mother | `si50guxo` | `s3fb5f8515` | `scqvthuw` |
| Emergency | `s44cf2e02c` | - | `se02fe585b` |

### Educators Table (from SmartSuite `Educators` app)
| Supabase Column | SmartSuite Field Slug | SmartSuite Label |
|-----------------|----------------------|------------------|
| full_name | `title` or `sfc8051134` | Name / Educator's Full Name |
| email | `s5857c9c02` | Email |
| date_of_birth | `s835fc0abc` | DOB |
| aadhaar_number | `s323b053a3` | Aadhar Number |
| emergency_contact_number | `sf5d8225d5` | Emergency contact number |
| photo_url | `sf72245ce6` | Photo |
| subjects (linked) | `s995182a61` | Link to Subjects |
| classes (linked) | `scjyrkyd` | Link to Classes |

### Subjects (from SmartSuite `Subjects` app)
| Supabase Column | SmartSuite Field Slug | SmartSuite Label |
|-----------------|----------------------|------------------|
| name | `title` | Title |
| description | `description` | Description |
| educators (linked) | `sdx360r0` | Link to Educators |
| classes (linked) | `s3fx9t5p` | Link to Classes |
| department | `s0gdktpy` | Link to Departments 1 |

### Study Centres (from SmartSuite `Study Centre` app)
| Supabase Column | SmartSuite Field Slug | SmartSuite Label |
|-----------------|----------------------|------------------|
| name | `s3b5ac29df` | Study Centre |
| section | `sac2m8u6` | Section |
| educator (linked) | `s12060e9df` | Study Centre Educator |

---

## Updated RLS Policies

All existing RLS remains, PLUS:

### Educators Table
- Teachers can view their own record
- Teachers can view all students in their assigned study centres
- Teachers can view all guardians of their students
- Admins can view/manage all educators

### Subjects, Study Centres, Departments
- All staff (admin/teacher) can SELECT
- Only admins can INSERT/UPDATE/DELETE

---

## Import Strategy

### Phase 1: Academic Structure (Reference Data)
1. Import Departments (15 records)
2. Import Subjects (18 records)
3. Import Study Centres (30 records)

### Phase 2: People
4. Import Educators (71 records)
5. Import Students (1565 records)
6. Import Guardians (~3000-4000 records, derived from students)

### Phase 3: Relationships
7. Link educators → subjects
8. Link educators → study centres
9. Link students → guardians
10. Link students → study centres
11. (Optional) Link students → subjects

---

## Questions for You

1. **Student-Subject linking**: Should we import this for Phase 0? It's only relevant for grades with electives (probably grades 9-12). We can skip for now if it's complex.

2. **Study Centre vs Section**: I see both fields. Are they:
   - Study Centre = grade level group (e.g., "SC 3")
   - Section = classroom division (e.g., "A", "B", "C")

3. **Class Educators**: Should we track:
   - Homeroom teacher (primary educator for a study centre)?
   - Subject teacher (educator teaching specific subject to that class)?
   - Both?

4. **Gender values**: SmartSuite stores UUIDs. Should I create a lookup table or just store text values directly?

Let me know and I'll proceed with the expanded migration!
