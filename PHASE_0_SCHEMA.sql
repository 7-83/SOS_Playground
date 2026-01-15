-- ============================================
-- PHASE 0: School Operating System - Database Schema
-- ============================================
-- Sanskriti The Gurukul
-- 1565 students, ~150 staff
-- Core tables: students, guardians, student_guardians, user_roles
-- ============================================

-- User role enum
CREATE TYPE user_role AS ENUM ('admin', 'teacher', 'parent');

-- Guardian relationship enum
CREATE TYPE guardian_relationship AS ENUM ('father', 'mother', 'emergency', 'other');

-- ============================================
-- STUDENTS TABLE
-- ============================================
CREATE TABLE students (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

  -- Core identity
  admission_no TEXT NOT NULL UNIQUE,
  full_name TEXT NOT NULL,
  grade TEXT NOT NULL,
  section TEXT,

  -- Personal details
  date_of_birth DATE,
  gender TEXT,

  -- Contact
  student_email TEXT,
  student_phone TEXT,

  -- Address
  residential_address JSONB,

  -- School organization
  study_center TEXT,
  house TEXT,
  roll_number TEXT,

  -- System fields
  smartsuite_id TEXT UNIQUE,  -- Reference to SmartSuite record
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- Indexes for common queries
CREATE INDEX idx_students_grade ON students(grade);
CREATE INDEX idx_students_section ON students(section);
CREATE INDEX idx_students_admission_no ON students(admission_no);
CREATE INDEX idx_students_smartsuite_id ON students(smartsuite_id);

-- ============================================
-- GUARDIANS TABLE
-- ============================================
CREATE TABLE guardians (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

  -- Auth link (nullable - populated when parent creates account)
  user_id UUID UNIQUE REFERENCES auth.users(id) ON DELETE SET NULL,

  -- Identity
  full_name TEXT NOT NULL,
  email TEXT,
  phone_number TEXT,

  -- Additional info
  occupation TEXT,
  office_address JSONB,

  -- System fields
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- Indexes
CREATE INDEX idx_guardians_email ON guardians(email);
CREATE INDEX idx_guardians_phone ON guardians(phone_number);
CREATE INDEX idx_guardians_user_id ON guardians(user_id);

-- ============================================
-- STUDENT_GUARDIANS JUNCTION TABLE
-- ============================================
CREATE TABLE student_guardians (
  student_id UUID NOT NULL REFERENCES students(id) ON DELETE CASCADE,
  guardian_id UUID NOT NULL REFERENCES guardians(id) ON DELETE CASCADE,
  relationship guardian_relationship NOT NULL,
  is_primary BOOLEAN DEFAULT false,

  PRIMARY KEY (student_id, guardian_id),

  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- Indexes for queries
CREATE INDEX idx_student_guardians_student ON student_guardians(student_id);
CREATE INDEX idx_student_guardians_guardian ON student_guardians(guardian_id);
CREATE INDEX idx_student_guardians_relationship ON student_guardians(relationship);

-- ============================================
-- USER_ROLES TABLE
-- ============================================
CREATE TABLE user_roles (
  user_id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  role user_role NOT NULL,

  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- Index for role lookups
CREATE INDEX idx_user_roles_role ON user_roles(role);

-- ============================================
-- HELPER FUNCTION
-- ============================================
-- Get the role of the current authenticated user
CREATE OR REPLACE FUNCTION auth.user_role()
RETURNS user_role AS $$
  SELECT role FROM user_roles WHERE user_id = auth.uid()
$$ LANGUAGE SQL STABLE SECURITY DEFINER;

-- ============================================
-- ROW LEVEL SECURITY - ENABLE ON ALL TABLES
-- ============================================
ALTER TABLE students ENABLE ROW LEVEL SECURITY;
ALTER TABLE guardians ENABLE ROW LEVEL SECURITY;
ALTER TABLE student_guardians ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_roles ENABLE ROW LEVEL SECURITY;

-- ============================================
-- RLS POLICIES: STUDENTS TABLE
-- ============================================

-- Parents can SELECT only their children
CREATE POLICY "Parents can view their own students"
  ON students FOR SELECT
  USING (
    auth.user_role() = 'parent' AND
    id IN (
      SELECT sg.student_id
      FROM student_guardians sg
      INNER JOIN guardians g ON sg.guardian_id = g.id
      WHERE g.user_id = auth.uid()
    )
  );

-- Staff (admins and teachers) can SELECT all students
CREATE POLICY "Staff can view all students"
  ON students FOR SELECT
  USING (auth.user_role() IN ('admin', 'teacher'));

-- Only admins can INSERT students
CREATE POLICY "Admins can insert students"
  ON students FOR INSERT
  WITH CHECK (auth.user_role() = 'admin');

-- Only admins can UPDATE students
CREATE POLICY "Admins can update students"
  ON students FOR UPDATE
  USING (auth.user_role() = 'admin');

-- Only admins can DELETE students
CREATE POLICY "Admins can delete students"
  ON students FOR DELETE
  USING (auth.user_role() = 'admin');

-- ============================================
-- RLS POLICIES: GUARDIANS TABLE
-- ============================================

-- Parents can view their own guardian record
CREATE POLICY "Parents can view their own guardian record"
  ON guardians FOR SELECT
  USING (
    auth.user_role() = 'parent' AND
    user_id = auth.uid()
  );

-- Staff can view all guardians
CREATE POLICY "Staff can view all guardians"
  ON guardians FOR SELECT
  USING (auth.user_role() IN ('admin', 'teacher'));

-- Only admins can manage guardians
CREATE POLICY "Admins can manage guardians"
  ON guardians FOR ALL
  USING (auth.user_role() = 'admin');

-- ============================================
-- RLS POLICIES: STUDENT_GUARDIANS TABLE
-- ============================================

-- Parents can view their own links
CREATE POLICY "Parents can view their student links"
  ON student_guardians FOR SELECT
  USING (
    auth.user_role() = 'parent' AND
    guardian_id IN (
      SELECT id FROM guardians WHERE user_id = auth.uid()
    )
  );

-- Staff can view all links
CREATE POLICY "Staff can view all student_guardian links"
  ON student_guardians FOR SELECT
  USING (auth.user_role() IN ('admin', 'teacher'));

-- Only admins can manage links
CREATE POLICY "Admins can manage student_guardian links"
  ON student_guardians FOR ALL
  USING (auth.user_role() = 'admin');

-- ============================================
-- RLS POLICIES: USER_ROLES TABLE
-- ============================================

-- Users can view their own role
CREATE POLICY "Users can view their own role"
  ON user_roles FOR SELECT
  USING (user_id = auth.uid());

-- Staff can view all roles
CREATE POLICY "Staff can view all roles"
  ON user_roles FOR SELECT
  USING (auth.user_role() IN ('admin', 'teacher'));

-- Only admins can manage roles
CREATE POLICY "Admins can manage user_roles"
  ON user_roles FOR ALL
  USING (auth.user_role() = 'admin');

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

CREATE TRIGGER update_user_roles_updated_at
  BEFORE UPDATE ON user_roles
  FOR EACH ROW
  EXECUTE FUNCTION update_updated_at_column();

-- ============================================
-- COMMENTS (Documentation)
-- ============================================

COMMENT ON TABLE students IS 'Core student records for K-12 school (~1600 students)';
COMMENT ON TABLE guardians IS 'Parent/guardian contact information. Linked to auth.users when they create accounts.';
COMMENT ON TABLE student_guardians IS 'Many-to-many relationship between students and guardians with relationship type';
COMMENT ON TABLE user_roles IS 'Maps Supabase auth users to system roles (admin/teacher/parent)';

COMMENT ON COLUMN guardians.user_id IS 'Nullable FK to auth.users. Populated when parent creates account via email/password auth';
COMMENT ON COLUMN students.smartsuite_id IS 'Original SmartSuite record ID for data sync and migration tracking';
