# SmartSuite Data Analysis

## Overview
- **Total Students**: 125 records
- **Source Table**: `Students` (ID: 65f51c7685c762b307875a14)

## Key Fields Identified

### Student Core Data
- `title` - Student name + grade (e.g., "Samriddhi Mukherjee | 6 - E")
- `autonumber` - Auto-incrementing number (can be used as admission_no)
- `sa03d902fb` - Full Name (fullnamefield) - **MOSTLY EMPTY**
- `s034349d4d` - Student Name (fullnamefield) - Alternative name field
- `s6e17b5a48` - Date of birth
- `sh2yotja` - Section 24-25 (current section)
- `s44b66d63a` - Section (another section field)
- `s41be72ed7` - Gender (UUID reference to lookup table)
- `s71c3d63b0` - Roll Number
- `s9e22bb758` - Student's Aadhaar Number
- `s978f80f63` - Residential Address (addressfield)
- `sw4jpqzb` - Study Center
- `s3ca376a8f` - House | 2025-26

### Contact Information

#### Student
- `s252c95895` - Student Email ID (e.g., samriddhi.mukherjee2025@sanskritithegurukul.in)
- `sdd49f9ade` - Student's Phone Number

#### Father
- `s841d60e39` - Father's Name (fullnamefield)
- `s7efb149b7` - Father's Phone No (phonefield with country code)
- `sd1f616dc5` - Father's Email ID
- `s4673fcb6f` - Father's Occupation
- `sa5u4bh0` - Father's Office Address

#### Mother
- `si50guxo` - Mother's Name (fullnamefield)
- `scqvthuw` - Mother's Phone No (phonefield with country code)
- `s3fb5f8515` - Mother's Email ID
- `s1sabetf` - Mother's Occupation
- `s5xkht98` - Mother's Office Address

#### Emergency
- `s44cf2e02c` - Emergency contact (fullnamefield)
- `se02fe585b` - Emergency contact's phone number

### Data Quality Observations

1. **Name Field**: The `full_name` field (sa03d902fb) is mostly empty. The `title` field contains the actual student name + grade info.

2. **Multiple Guardian Model**: Data shows separate fields for Father and Mother, not a generic "guardians" approach.

3. **Phone Numbers**: Stored as objects with country code, formatted number, etc.:
   ```json
   {
     "phone_country": "IN",
     "phone_number": "94350 29066",
     "sys_root": "919435029066",
     "sys_title": "+91 94350 29066"
   }
   ```

4. **Email**: Stored as arrays (can have multiple emails per parent)

5. **Section/Grade**: There are TWO section fields - need to determine which is primary

## Proposed Supabase Schema Adjustments

Based on actual data, we should:

### 1. **Students Table**
```sql
students (
  id UUID PRIMARY KEY,
  admission_no TEXT UNIQUE,  -- Use autonumber from SmartSuite
  full_name TEXT,            -- Parse from title field
  grade TEXT,                -- Parse from title field
  section TEXT,              -- From sh2yotja or s44b66d63a
  date_of_birth DATE,
  gender TEXT,
  aadhaar_number TEXT,
  residential_address JSONB, -- Store full address object
  student_email TEXT,
  student_phone TEXT,
  study_center TEXT,
  house TEXT,
  smartsuite_id TEXT UNIQUE, -- Keep reference to original record
  created_at TIMESTAMPTZ
)
```

### 2. **Guardians Table** (Modified)
Instead of generic guardians, we have explicit father/mother fields. Two options:

**Option A: Separate Father/Mother Tables** (mirrors SmartSuite exactly)
**Option B: Unified Guardians with Relationship Type** (more flexible)

I recommend **Option B** for Phase 0:

```sql
guardians (
  id UUID PRIMARY KEY,
  user_id UUID REFERENCES auth.users(id),  -- Nullable initially
  full_name TEXT,
  phone_number TEXT,
  email TEXT,
  occupation TEXT,
  office_address JSONB,
  created_at TIMESTAMPTZ
)

student_guardians (
  student_id UUID REFERENCES students(id),
  guardian_id UUID REFERENCES guardians(id),
  relationship TEXT,  -- 'father', 'mother', 'emergency'
  is_primary BOOLEAN,
  PRIMARY KEY (student_id, guardian_id, relationship)
)
```

### 3. **Emergency Contacts**
Can be handled as guardians with relationship = 'emergency'

## Migration Strategy

### Phase 1: Extract and Transform
1. Parse `title` field to extract name and grade
2. Extract phone numbers from complex objects
3. Flatten email arrays
4. Create guardian records for each father/mother
5. Link students to guardians

### Phase 2: Import
1. Create students
2. Create guardians (fathers, mothers, emergency contacts)
3. Create student_guardian links

## Questions to Resolve

1. **Which section field is primary?** `sh2yotja` (Section 24-25) or `s44b66d63a` (Section)?

2. **Should we preserve SmartSuite IDs?** Yes - add `smartsuite_id` to enable incremental sync

3. **Gender handling**: SmartSuite stores UUIDs. Should we map to text values or preserve lookup?

4. **Empty vs. Missing Data**: Many records have empty parent contact info. Should we create guardian records anyway or skip?

5. **Email Login**: If mother has email, father doesn't - who gets the parent login? Or both separately?
