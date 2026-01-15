-- ============================================
-- PHASE 0: School Operating System - Core Schema
-- ============================================
-- Sanskriti The Gurukul
-- Three-sided data model: Students + Educators + Academic Structure
-- ============================================

-- ============================================
-- ENUMS
-- ============================================

CREATE TYPE user_role AS ENUM ('admin', 'teacher', 'parent');
CREATE TYPE guardian_relationship AS ENUM ('father', 'mother', 'emergency', 'other');
CREATE TYPE gender_type AS ENUM ('male', 'female', 'other', 'prefer_not_to_say');

-- ============================================
-- LOOKUP TABLES (For Rich Filtering/Sorting)
-- ============================================

-- Genders (referenced by students and educators)
CREATE TABLE genders (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name gender_type UNIQUE NOT NULL,
  display_label TEXT NOT NULL,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- Pre-populate standard genders
INSERT INTO genders (name, display_label) VALUES
  ('male', 'Male'),
  ('female', 'Female'),
  ('other', 'Other'),
  ('prefer_not_to_say', 'Prefer not to say');

-- Houses (for house system - sports, activities, etc.)
CREATE TABLE houses (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT UNIQUE NOT NULL,
  color TEXT,  -- For UI display
  smartsuite_id TEXT UNIQUE,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- Departments (academic organization)
CREATE TABLE departments (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT UNIQUE NOT NULL,
  description TEXT,
  smartsuite_id TEXT UNIQUE,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- Subjects (for teaching assignments and student enrollment)
CREATE TABLE subjects (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT UNIQUE NOT NULL,
  description TEXT,
  department_id UUID REFERENCES departments(id) ON DELETE SET NULL,
  smartsuite_id TEXT UNIQUE,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_subjects_department ON subjects(department_id);

-- Study Centres (grade-level groups: SC 1, SC 2, Budding Hive, etc.)
CREATE TABLE study_centres (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL,              -- e.g., "SC 3", "Budding Hive"
  section TEXT,                    -- e.g., "A", "B", "C"
  grade_level TEXT,                -- Parsed/derived grade level
  smartsuite_id TEXT UNIQUE,
  created_at TIMESTAMPTZ DEFAULT NOW(),

  UNIQUE(name, section)
);

CREATE INDEX idx_study_centres_name ON study_centres(name);
CREATE INDEX idx_study_centres_section ON study_centres(section);

-- ============================================
-- CORE PEOPLE TABLES
-- ============================================

-- Educators (teachers and staff)
CREATE TABLE educators (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

  -- Auth (Google SSO)
  user_id UUID UNIQUE REFERENCES auth.users(id) ON DELETE SET NULL,

  -- Identity
  full_name TEXT NOT NULL,
  email TEXT UNIQUE NOT NULL,  -- School email
  phone_number TEXT,

  -- Personal
  date_of_birth DATE,
  gender_id UUID REFERENCES genders(id),
  aadhaar_number TEXT,
  emergency_contact_number TEXT,
  photo_url TEXT,

  -- System
  smartsuite_id TEXT UNIQUE,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_educators_email ON educators(email);
CREATE INDEX idx_educators_user_id ON educators(user_id);
CREATE INDEX idx_educators_gender ON educators(gender_id);

-- Students
CREATE TABLE students (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

  -- Core identity
  admission_no TEXT UNIQUE NOT NULL,
  full_name TEXT NOT NULL,

  -- Academic placement
  grade TEXT NOT NULL,
  section TEXT,
  study_centre_id UUID REFERENCES study_centres(id) ON DELETE SET NULL,
  house_id UUID REFERENCES houses(id) ON DELETE SET NULL,
  roll_number TEXT,

  -- Personal
  date_of_birth DATE,
  gender_id UUID REFERENCES genders(id),

  -- Contact
  student_email TEXT,  -- School-assigned email
  student_phone TEXT,
  residential_address JSONB,

  -- System
  smartsuite_id TEXT UNIQUE,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_students_grade ON students(grade);
CREATE INDEX idx_students_section ON students(section);
CREATE INDEX idx_students_admission_no ON students(admission_no);
CREATE INDEX idx_students_study_centre ON students(study_centre_id);
CREATE INDEX idx_students_house ON students(house_id);
CREATE INDEX idx_students_gender ON students(gender_id);
CREATE INDEX idx_students_smartsuite_id ON students(smartsuite_id);

-- Guardians (parents and emergency contacts)
CREATE TABLE guardians (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

  -- Auth (email/password for parent portal)
  user_id UUID UNIQUE REFERENCES auth.users(id) ON DELETE SET NULL,

  -- Identity
  full_name TEXT NOT NULL,
  email TEXT,
  phone_number TEXT,

  -- Additional info
  occupation TEXT,
  office_address JSONB,

  -- System
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_guardians_email ON guardians(email);
CREATE INDEX idx_guardians_phone ON guardians(phone_number);
CREATE INDEX idx_guardians_user_id ON guardians(user_id);

-- User Roles (maps auth.users to system roles)
CREATE TABLE user_roles (
  user_id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  role user_role NOT NULL,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_user_roles_role ON user_roles(role);

-- ============================================
-- JUNCTION TABLES (Relationships)
-- ============================================

-- Student ↔ Guardian (many-to-many with relationship type)
CREATE TABLE student_guardians (
  student_id UUID NOT NULL REFERENCES students(id) ON DELETE CASCADE,
  guardian_id UUID NOT NULL REFERENCES guardians(id) ON DELETE CASCADE,
  relationship guardian_relationship NOT NULL,
  is_primary BOOLEAN DEFAULT false,
  created_at TIMESTAMPTZ DEFAULT NOW(),

  PRIMARY KEY (student_id, guardian_id)
);

CREATE INDEX idx_student_guardians_student ON student_guardians(student_id);
CREATE INDEX idx_student_guardians_guardian ON student_guardians(guardian_id);
CREATE INDEX idx_student_guardians_relationship ON student_guardians(relationship);

-- Educator ↔ Subject (many-to-many: teachers teach multiple subjects)
CREATE TABLE educator_subjects (
  educator_id UUID NOT NULL REFERENCES educators(id) ON DELETE CASCADE,
  subject_id UUID NOT NULL REFERENCES subjects(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ DEFAULT NOW(),

  PRIMARY KEY (educator_id, subject_id)
);

CREATE INDEX idx_educator_subjects_educator ON educator_subjects(educator_id);
CREATE INDEX idx_educator_subjects_subject ON educator_subjects(subject_id);

-- Educator ↔ Study Centre (many-to-many: teachers assigned to multiple classes)
CREATE TABLE educator_study_centres (
  educator_id UUID NOT NULL REFERENCES educators(id) ON DELETE CASCADE,
  study_centre_id UUID NOT NULL REFERENCES study_centres(id) ON DELETE CASCADE,
  is_homeroom BOOLEAN DEFAULT false,  -- Is this their primary/homeroom class?
  created_at TIMESTAMPTZ DEFAULT NOW(),

  PRIMARY KEY (educator_id, study_centre_id)
);

CREATE INDEX idx_educator_study_centres_educator ON educator_study_centres(educator_id);
CREATE INDEX idx_educator_study_centres_study_centre ON educator_study_centres(study_centre_id);
CREATE INDEX idx_educator_study_centres_homeroom ON educator_study_centres(is_homeroom);

-- ============================================
-- HELPER FUNCTIONS
-- ============================================

-- Get the role of the current authenticated user
CREATE OR REPLACE FUNCTION public.get_user_role()
RETURNS user_role AS $$
  SELECT role FROM user_roles WHERE user_id = auth.uid()
$$ LANGUAGE SQL STABLE SECURITY DEFINER;

-- ============================================
-- ROW LEVEL SECURITY - ENABLE
-- ============================================

ALTER TABLE students ENABLE ROW LEVEL SECURITY;
ALTER TABLE guardians ENABLE ROW LEVEL SECURITY;
ALTER TABLE student_guardians ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_roles ENABLE ROW LEVEL SECURITY;
ALTER TABLE educators ENABLE ROW LEVEL SECURITY;
ALTER TABLE subjects ENABLE ROW LEVEL SECURITY;
ALTER TABLE departments ENABLE ROW LEVEL SECURITY;
ALTER TABLE study_centres ENABLE ROW LEVEL SECURITY;
ALTER TABLE houses ENABLE ROW LEVEL SECURITY;
ALTER TABLE genders ENABLE ROW LEVEL SECURITY;
ALTER TABLE educator_subjects ENABLE ROW LEVEL SECURITY;
ALTER TABLE educator_study_centres ENABLE ROW LEVEL SECURITY;

-- ============================================
-- RLS POLICIES: STUDENTS
-- ============================================

CREATE POLICY "Parents can view their own students"
  ON students FOR SELECT
  USING (
    public.get_user_role() = 'parent' AND
    id IN (
      SELECT sg.student_id
      FROM student_guardians sg
      INNER JOIN guardians g ON sg.guardian_id = g.id
      WHERE g.user_id = auth.uid()
    )
  );

CREATE POLICY "Staff can view all students"
  ON students FOR SELECT
  USING (public.get_user_role() IN ('admin', 'teacher'));

CREATE POLICY "Admins can insert students"
  ON students FOR INSERT
  WITH CHECK (public.get_user_role() = 'admin');

CREATE POLICY "Admins can update students"
  ON students FOR UPDATE
  USING (public.get_user_role() = 'admin');

CREATE POLICY "Admins can delete students"
  ON students FOR DELETE
  USING (public.get_user_role() = 'admin');

-- ============================================
-- RLS POLICIES: GUARDIANS
-- ============================================

CREATE POLICY "Parents can view their own guardian record"
  ON guardians FOR SELECT
  USING (
    public.get_user_role() = 'parent' AND
    user_id = auth.uid()
  );

CREATE POLICY "Staff can view all guardians"
  ON guardians FOR SELECT
  USING (public.get_user_role() IN ('admin', 'teacher'));

CREATE POLICY "Admins can manage guardians"
  ON guardians FOR ALL
  USING (public.get_user_role() = 'admin');

-- ============================================
-- RLS POLICIES: STUDENT_GUARDIANS
-- ============================================

CREATE POLICY "Parents can view their student links"
  ON student_guardians FOR SELECT
  USING (
    public.get_user_role() = 'parent' AND
    guardian_id IN (
      SELECT id FROM guardians WHERE user_id = auth.uid()
    )
  );

CREATE POLICY "Staff can view all student_guardian links"
  ON student_guardians FOR SELECT
  USING (public.get_user_role() IN ('admin', 'teacher'));

CREATE POLICY "Admins can manage student_guardian links"
  ON student_guardians FOR ALL
  USING (public.get_user_role() = 'admin');

-- ============================================
-- RLS POLICIES: USER_ROLES
-- ============================================

CREATE POLICY "Users can view their own role"
  ON user_roles FOR SELECT
  USING (user_id = auth.uid());

CREATE POLICY "Staff can view all roles"
  ON user_roles FOR SELECT
  USING (public.get_user_role() IN ('admin', 'teacher'));

CREATE POLICY "Admins can manage user_roles"
  ON user_roles FOR ALL
  USING (public.get_user_role() = 'admin');

-- ============================================
-- RLS POLICIES: EDUCATORS
-- ============================================

CREATE POLICY "Teachers can view their own record"
  ON educators FOR SELECT
  USING (
    public.get_user_role() = 'teacher' AND
    user_id = auth.uid()
  );

CREATE POLICY "Staff can view all educators"
  ON educators FOR SELECT
  USING (public.get_user_role() IN ('admin', 'teacher'));

CREATE POLICY "Admins can manage educators"
  ON educators FOR ALL
  USING (public.get_user_role() = 'admin');

-- ============================================
-- RLS POLICIES: LOOKUP TABLES
-- ============================================
-- All staff and parents can read lookup tables for filtering

CREATE POLICY "Authenticated users can view genders"
  ON genders FOR SELECT
  USING (auth.uid() IS NOT NULL);

CREATE POLICY "Authenticated users can view houses"
  ON houses FOR SELECT
  USING (auth.uid() IS NOT NULL);

CREATE POLICY "Authenticated users can view departments"
  ON departments FOR SELECT
  USING (auth.uid() IS NOT NULL);

CREATE POLICY "Authenticated users can view subjects"
  ON subjects FOR SELECT
  USING (auth.uid() IS NOT NULL);

CREATE POLICY "Authenticated users can view study_centres"
  ON study_centres FOR SELECT
  USING (auth.uid() IS NOT NULL);

-- Only admins can manage lookup tables
CREATE POLICY "Admins can manage genders"
  ON genders FOR ALL
  USING (public.get_user_role() = 'admin');

CREATE POLICY "Admins can manage houses"
  ON houses FOR ALL
  USING (public.get_user_role() = 'admin');

CREATE POLICY "Admins can manage departments"
  ON departments FOR ALL
  USING (public.get_user_role() = 'admin');

CREATE POLICY "Admins can manage subjects"
  ON subjects FOR ALL
  USING (public.get_user_role() = 'admin');

CREATE POLICY "Admins can manage study_centres"
  ON study_centres FOR ALL
  USING (public.get_user_role() = 'admin');

-- ============================================
-- RLS POLICIES: JUNCTION TABLES
-- ============================================

CREATE POLICY "Staff can view educator_subjects"
  ON educator_subjects FOR SELECT
  USING (public.get_user_role() IN ('admin', 'teacher'));

CREATE POLICY "Admins can manage educator_subjects"
  ON educator_subjects FOR ALL
  USING (public.get_user_role() = 'admin');

CREATE POLICY "Staff can view educator_study_centres"
  ON educator_study_centres FOR SELECT
  USING (public.get_user_role() IN ('admin', 'teacher'));

CREATE POLICY "Admins can manage educator_study_centres"
  ON educator_study_centres FOR ALL
  USING (public.get_user_role() = 'admin');

-- ============================================
-- TRIGGERS: AUTO-UPDATE TIMESTAMPS
-- ============================================

CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER update_students_updated_at
  BEFORE UPDATE ON students
  FOR EACH ROW
  EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_guardians_updated_at
  BEFORE UPDATE ON guardians
  FOR EACH ROW
  EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_educators_updated_at
  BEFORE UPDATE ON educators
  FOR EACH ROW
  EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_user_roles_updated_at
  BEFORE UPDATE ON user_roles
  FOR EACH ROW
  EXECUTE FUNCTION update_updated_at_column();

-- ============================================
-- COMMENTS (Documentation)
-- ============================================

COMMENT ON TABLE students IS 'Core student records (1565 students)';
COMMENT ON TABLE guardians IS 'Parent/guardian contacts. Linked to auth.users for portal access.';
COMMENT ON TABLE student_guardians IS 'Many-to-many: students ↔ guardians with relationship type';
COMMENT ON TABLE educators IS 'Teachers and staff (71 educators). Linked to auth.users for Google SSO.';
COMMENT ON TABLE subjects IS 'Academic subjects taught at school';
COMMENT ON TABLE departments IS 'Academic departments (organizational hierarchy)';
COMMENT ON TABLE study_centres IS 'Grade-level groups and sections (SC 1-A, SC 2-B, etc.)';
COMMENT ON TABLE houses IS 'House system for sports/activities/competitions';
COMMENT ON TABLE genders IS 'Gender lookup table for rich filtering';
COMMENT ON TABLE user_roles IS 'Maps auth.users to system roles (admin/teacher/parent)';
COMMENT ON TABLE educator_subjects IS 'Many-to-many: educators ↔ subjects they teach';
COMMENT ON TABLE educator_study_centres IS 'Many-to-many: educators ↔ study centres they teach';

COMMENT ON COLUMN guardians.user_id IS 'Nullable FK to auth.users. Populated when parent creates email/password account.';
COMMENT ON COLUMN educators.user_id IS 'Nullable FK to auth.users. Populated when teacher logs in via Google SSO.';
COMMENT ON COLUMN students.smartsuite_id IS 'Original SmartSuite record ID for sync tracking';
COMMENT ON COLUMN educator_study_centres.is_homeroom IS 'TRUE if this educator is the homeroom/primary teacher for this study centre';
