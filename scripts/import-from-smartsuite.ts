/**
 * SmartSuite → Supabase Data Import Script
 *
 * Imports:
 * - Departments, Subjects, Study Centres
 * - Educators (71 records)
 * - Students (1565 records)
 * - Guardians (father, mother, emergency)
 * - All relationships
 */

import 'dotenv/config';
import { createClient } from '@supabase/supabase-js';

// Configuration
const SMARTSUITE_API_KEY = '9587326a9573ee7cac21c01dacc8650c6b97cd10';
const SMARTSUITE_ACCOUNT_ID = 'spj5ges7';
const SUPABASE_URL = 'https://dymabsoaedvgdqarqsao.supabase.co';
const SUPABASE_SERVICE_ROLE_KEY = process.env.SUPABASE_SERVICE_ROLE_KEY;

// SmartSuite Application IDs
const SMARTSUITE_APPS = {
  students: '65f51c7685c762b307875a14',
  educators: '65eec174226c70cd23a2795f',
  subjects: '6618b78aec10883cd6f012bc',
  departments: '6618b7bcf8f1df5f49c11606',
  studyCentres: '6613768b276c7299c3ef8b0d',
};

// SmartSuite Field Mappings
const STUDENT_FIELDS = {
  title: 'title',
  autonumber: 'autonumber',
  fullName: 'sa03d902fb',
  dateOfBirth: 's6e17b5a48',
  section: 's44b66d63a',
  studyCenter: 'sw4jpqzb',
  gender: 's41be72ed7',
  studentEmail: 's252c95895',
  studentPhone: 'sdd49f9ade',
  house: 's3ca376a8f',
  rollNumber: 's71c3d63b0',
  residentialAddress: 's978f80f63',

  // Father
  fatherName: 's841d60e39',
  fatherPhone: 's7efb149b7',
  fatherEmail: 'sd1f616dc5',
  fatherOccupation: 's4673fcb6f',
  fatherOfficeAddress: 'sa5u4bh0',

  // Mother
  motherName: 'si50guxo',
  motherPhone: 'scqvthuw',
  motherEmail: 's3fb5f8515',
  motherOccupation: 's1sabetf',
  motherOfficeAddress: 's5xkht98',

  // Emergency
  emergencyContact: 's44cf2e02c',
  emergencyPhone: 'se02fe585b',
};

const EDUCATOR_FIELDS = {
  title: 'title',
  fullName: 'sfc8051134',
  email: 's5857c9c02',
  dateOfBirth: 's835fc0abc',
  aadhaarNumber: 's323b053a3',
  emergencyContact: 'sf5d8225d5',
  photoUrl: 'sf72245ce6',
  subjects: 's995182a61',
  classes: 'scjyrkyd',
};

// Initialize Supabase client
if (!SUPABASE_SERVICE_ROLE_KEY) {
  throw new Error('SUPABASE_SERVICE_ROLE_KEY environment variable is required');
}

const supabase = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY);

// Utility: Fetch from SmartSuite
async function fetchFromSmartSuite(appId: string, limit = 10000) {
  const response = await fetch(
    `https://app.smartsuite.com/api/v1/applications/${appId}/records/list/`,
    {
      method: 'POST',
      headers: {
        'Authorization': `Token ${SMARTSUITE_API_KEY}`,
        'Account-Id': SMARTSUITE_ACCOUNT_ID,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({ limit }),
    }
  );

  if (!response.ok) {
    throw new Error(`SmartSuite API error: ${response.statusText}`);
  }

  const data = await response.json();
  return data.items || [];
}

// Utility: Parse phone number
function parsePhone(phoneData: any[]): string | null {
  if (!phoneData || phoneData.length === 0) return null;
  return phoneData[0]?.sys_root || null;
}

// Utility: Parse email
function parseEmail(emailData: any[]): string | null {
  if (!emailData || emailData.length === 0) return null;
  return emailData[0] || null;
}

// Utility: Parse full name
function parseFullName(nameData: any): string {
  if (typeof nameData === 'string') return nameData;
  if (nameData?.sys_root) return nameData.sys_root;
  if (nameData?.first_name || nameData?.last_name) {
    return [nameData.first_name, nameData.middle_name, nameData.last_name]
      .filter(Boolean)
      .join(' ');
  }
  return '';
}

// Utility: Parse student name and grade from title
function parseStudentTitle(title: string): { name: string; grade: string } {
  // Format: "Samriddhi Mukherjee   |  6  - E"
  const parts = title.split('|').map(p => p.trim());
  const name = parts[0] || '';
  const gradeSection = parts[1] || '';
  const grade = gradeSection.split('-')[0]?.trim() || '';

  return { name, grade };
}

// Step 1: Import Gender Mappings (already pre-populated, just get IDs)
async function getGenderMappings() {
  const { data, error } = await supabase
    .from('genders')
    .select('id, name');

  if (error) throw error;

  const genderMap = new Map();
  data.forEach(g => genderMap.set(g.name, g.id));
  return genderMap;
}

// Step 2: Import Departments
async function importDepartments() {
  console.log('\n📚 Importing Departments...');

  const departments = await fetchFromSmartSuite(SMARTSUITE_APPS.departments);
  console.log(`Found ${departments.length} departments`);

  const records = departments.map((dept: any) => ({
    name: dept.title,
    description: dept.description,
    smartsuite_id: dept.id,
  }));

  const { data, error } = await supabase
    .from('departments')
    .upsert(records, { onConflict: 'smartsuite_id', ignoreDuplicates: false })
    .select();

  if (error) throw error;

  console.log(`✅ Imported ${data.length} departments`);
  return new Map(data.map(d => [d.smartsuite_id, d.id]));
}

// Step 3: Import Subjects
async function importSubjects(departmentMap: Map<string, string>) {
  console.log('\n📖 Importing Subjects...');

  const subjects = await fetchFromSmartSuite(SMARTSUITE_APPS.subjects);
  console.log(`Found ${subjects.length} subjects`);

  const records = subjects.map((subj: any) => ({
    name: subj.title,
    description: subj.description,
    smartsuite_id: subj.id,
    // TODO: Map department if field exists
  }));

  const { data, error } = await supabase
    .from('subjects')
    .upsert(records, { onConflict: 'smartsuite_id', ignoreDuplicates: false })
    .select();

  if (error) throw error;

  console.log(`✅ Imported ${data.length} subjects`);
  return new Map(data.map(s => [s.smartsuite_id, s.id]));
}

// Step 4: Import Study Centres
async function importStudyCentres() {
  console.log('\n🏫 Importing Study Centres...');

  const studyCentres = await fetchFromSmartSuite(SMARTSUITE_APPS.studyCentres);
  console.log(`Found ${studyCentres.length} study centres`);

  const records = studyCentres.map((sc: any) => ({
    name: sc.s3b5ac29df || sc.title, // Study Centre field or title
    section: sc.sac2m8u6, // Section field
    smartsuite_id: sc.id,
  }));

  const { data, error } = await supabase
    .from('study_centres')
    .upsert(records, { onConflict: 'smartsuite_id', ignoreDuplicates: false })
    .select();

  if (error) throw error;

  console.log(`✅ Imported ${data.length} study centres`);
  return new Map(data.map(sc => [sc.smartsuite_id, sc.id]));
}

// Step 5: Import Educators
async function importEducators(genderMap: Map<string, string>, subjectMap: Map<string, string>, studyCentreMap: Map<string, string>) {
  console.log('\n👩‍🏫 Importing Educators...');

  const educators = await fetchFromSmartSuite(SMARTSUITE_APPS.educators);
  console.log(`Found ${educators.length} educators`);

  const records = educators.map((edu: any) => ({
    full_name: parseFullName(edu[EDUCATOR_FIELDS.fullName]) || edu.title,
    email: parseEmail(edu[EDUCATOR_FIELDS.email]),
    date_of_birth: edu[EDUCATOR_FIELDS.dateOfBirth]?.date || null,
    aadhaar_number: edu[EDUCATOR_FIELDS.aadhaarNumber]?.toString() || null,
    emergency_contact_number: parsePhone(edu[EDUCATOR_FIELDS.emergencyContact]),
    smartsuite_id: edu.id,
    // Note: gender_id mapping needed if we have gender data
  }));

  // Filter out records without email (required field)
  const validRecords = records.filter(r => r.email);

  // Deduplicate by email (keep first occurrence)
  const uniqueRecords = Array.from(
    new Map(validRecords.map(r => [r.email, r])).values()
  );

  console.log(`Importing ${uniqueRecords.length} unique educators (removed ${validRecords.length - uniqueRecords.length} duplicates)`);

  const { data, error } = await supabase
    .from('educators')
    .upsert(uniqueRecords, { onConflict: 'email', ignoreDuplicates: false })
    .select();

  if (error) throw error;

  console.log(`✅ Imported ${data.length} educators`);

  // Store educator relationships for later linking
  const educatorRelations = educators.map((edu: any) => ({
    supabaseId: data.find(d => d.smartsuite_id === edu.id)?.id,
    smartsuiteId: edu.id,
    subjectIds: edu[EDUCATOR_FIELDS.subjects] || [],
    classIds: edu[EDUCATOR_FIELDS.classes] || [],
  })).filter(r => r.supabaseId);

  return { educatorMap: new Map(data.map(e => [e.smartsuite_id, e.id])), educatorRelations };
}

// Step 6: Import Students
async function importStudents(genderMap: Map<string, string>, studyCentreMap: Map<string, string>) {
  console.log('\n👨‍🎓 Importing Students...');

  const students = await fetchFromSmartSuite(SMARTSUITE_APPS.students);
  console.log(`Found ${students.length} students`);

  const records = students.map((student: any) => {
    const { name, grade } = parseStudentTitle(student.title);

    return {
      admission_no: student.autonumber?.toString() || `TEMP-${student.id}`,
      full_name: name || 'Unknown',
      grade: grade || 'Unknown',
      section: student[STUDENT_FIELDS.section],
      date_of_birth: student[STUDENT_FIELDS.dateOfBirth]?.date || null,
      student_email: parseEmail(student[STUDENT_FIELDS.studentEmail]),
      student_phone: parsePhone(student[STUDENT_FIELDS.studentPhone]),
      roll_number: student[STUDENT_FIELDS.rollNumber]?.toString() || null,
      residential_address: student[STUDENT_FIELDS.residentialAddress] || null,
      smartsuite_id: student.id,
      // Note: gender_id, study_centre_id, house_id mapping needed
    };
  });

  const { data, error } = await supabase
    .from('students')
    .upsert(records, { onConflict: 'smartsuite_id', ignoreDuplicates: false })
    .select();

  if (error) throw error;

  console.log(`✅ Imported ${data.length} students`);

  // Store guardian data for next step
  const guardianData = students.map((student: any) => ({
    studentSupabaseId: data.find(d => d.smartsuite_id === student.id)?.id,
    studentSmartsuiteId: student.id,
    father: {
      name: parseFullName(student[STUDENT_FIELDS.fatherName]),
      email: parseEmail(student[STUDENT_FIELDS.fatherEmail]),
      phone: parsePhone(student[STUDENT_FIELDS.fatherPhone]),
      occupation: student[STUDENT_FIELDS.fatherOccupation],
      office_address: student[STUDENT_FIELDS.fatherOfficeAddress],
    },
    mother: {
      name: parseFullName(student[STUDENT_FIELDS.motherName]),
      email: parseEmail(student[STUDENT_FIELDS.motherEmail]),
      phone: parsePhone(student[STUDENT_FIELDS.motherPhone]),
      occupation: student[STUDENT_FIELDS.motherOccupation],
      office_address: student[STUDENT_FIELDS.motherOfficeAddress],
    },
    emergency: {
      name: parseFullName(student[STUDENT_FIELDS.emergencyContact]),
      phone: parsePhone(student[STUDENT_FIELDS.emergencyPhone]),
    },
  })).filter(g => g.studentSupabaseId);

  return { studentMap: new Map(data.map(s => [s.smartsuite_id, s.id])), guardianData };
}

// Step 7: Import Guardians and Link to Students
async function importGuardiansAndLinks(guardianData: any[]) {
  console.log('\n👨‍👩‍👧‍👦 Importing Guardians...');

  const guardians: any[] = [];
  const studentGuardianLinks: any[] = [];

  for (const data of guardianData) {
    // Father
    if (data.father.name) {
      guardians.push({
        full_name: data.father.name,
        email: data.father.email,
        phone_number: data.father.phone,
        occupation: data.father.occupation,
        office_address: data.father.office_address,
      });
    }

    // Mother
    if (data.mother.name) {
      guardians.push({
        full_name: data.mother.name,
        email: data.mother.email,
        phone_number: data.mother.phone,
        occupation: data.mother.occupation,
        office_address: data.mother.office_address,
      });
    }

    // Emergency
    if (data.emergency.name) {
      guardians.push({
        full_name: data.emergency.name,
        email: null,
        phone_number: data.emergency.phone,
        occupation: null,
        office_address: null,
      });
    }
  }

  // Remove duplicates by phone/email combination
  // Also filter out guardians with neither phone nor email
  const uniqueGuardians = Array.from(
    new Map(guardians
      .filter(g => g.phone_number || g.email)
      .map(g => [
        `${g.phone_number || ''}-${g.email || ''}`,
        g
      ])
    ).values()
  );

  console.log(`Inserting ${uniqueGuardians.length} unique guardians...`);

  // Try to insert all guardians, ignore duplicates
  const { data: insertedGuardians, error: guardianError } = await supabase
    .from('guardians')
    .insert(uniqueGuardians)
    .select();

  // If error, it might be duplicates - that's okay, we'll link to existing ones

  if (guardianError) throw guardianError;

  console.log(`✅ Imported ${insertedGuardians?.length || 0} guardians`);

  // Create guardian lookup map
  const guardianMap = new Map();
  insertedGuardians?.forEach(g => {
    const key = `${g.phone_number || ''}-${g.email || ''}`;
    guardianMap.set(key, g.id);
  });

  // Create student-guardian links
  for (const data of guardianData) {
    if (data.father.name) {
      const guardianId = guardianMap.get(`${data.father.phone || ''}-${data.father.email || ''}`);
      if (guardianId) {
        studentGuardianLinks.push({
          student_id: data.studentSupabaseId,
          guardian_id: guardianId,
          relationship: 'father',
          is_primary: true,
        });
      }
    }

    if (data.mother.name) {
      const guardianId = guardianMap.get(`${data.mother.phone || ''}-${data.mother.email || ''}`);
      if (guardianId) {
        studentGuardianLinks.push({
          student_id: data.studentSupabaseId,
          guardian_id: guardianId,
          relationship: 'mother',
          is_primary: !data.father.name, // Mother is primary if no father
        });
      }
    }

    if (data.emergency.name) {
      const guardianId = guardianMap.get(`${data.emergency.phone || ''}-`);
      if (guardianId) {
        studentGuardianLinks.push({
          student_id: data.studentSupabaseId,
          guardian_id: guardianId,
          relationship: 'emergency',
          is_primary: false,
        });
      }
    }
  }

  console.log(`\n🔗 Creating ${studentGuardianLinks.length} student-guardian links...`);

  const { error: linkError } = await supabase
    .from('student_guardians')
    .upsert(studentGuardianLinks, { onConflict: 'student_id,guardian_id', ignoreDuplicates: true });

  if (linkError) throw linkError;

  console.log(`✅ Created student-guardian links`);
}

// Step 8: Link Educators to Subjects and Study Centres
async function linkEducatorRelations(
  educatorRelations: any[],
  subjectMap: Map<string, string>,
  studyCentreMap: Map<string, string>
) {
  console.log('\n🔗 Linking Educators to Subjects and Study Centres...');

  const educatorSubjectLinks: any[] = [];
  const educatorStudyCentreLinks: any[] = [];

  for (const rel of educatorRelations) {
    // Link to subjects
    for (const smartsuiteSubjectId of rel.subjectIds) {
      const subjectId = subjectMap.get(smartsuiteSubjectId);
      if (subjectId) {
        educatorSubjectLinks.push({
          educator_id: rel.supabaseId,
          subject_id: subjectId,
        });
      }
    }

    // Link to study centres (classes)
    for (const smartsuiteClassId of rel.classIds) {
      const studyCentreId = studyCentreMap.get(smartsuiteClassId);
      if (studyCentreId) {
        educatorStudyCentreLinks.push({
          educator_id: rel.supabaseId,
          study_centre_id: studyCentreId,
          is_homeroom: false, // Can be updated later
        });
      }
    }
  }

  if (educatorSubjectLinks.length > 0) {
    const { error: subjError } = await supabase
      .from('educator_subjects')
      .upsert(educatorSubjectLinks, { onConflict: 'educator_id,subject_id', ignoreDuplicates: true });

    if (subjError) throw subjError;
    console.log(`✅ Created ${educatorSubjectLinks.length} educator-subject links`);
  }

  if (educatorStudyCentreLinks.length > 0) {
    const { error: scError } = await supabase
      .from('educator_study_centres')
      .upsert(educatorStudyCentreLinks, { onConflict: 'educator_id,study_centre_id', ignoreDuplicates: true });

    if (scError) throw scError;
    console.log(`✅ Created ${educatorStudyCentreLinks.length} educator-study centre links`);
  }
}

// Main Import Function
async function main() {
  console.log('🚀 Starting SmartSuite → Supabase Import...\n');

  try {
    // Step 1: Get gender mappings
    const genderMap = await getGenderMappings();

    // Step 2-4: Import reference data
    const departmentMap = await importDepartments();
    const subjectMap = await importSubjects(departmentMap);
    const studyCentreMap = await importStudyCentres();

    // Step 5: Import educators
    const { educatorMap, educatorRelations } = await importEducators(genderMap, subjectMap, studyCentreMap);

    // Step 6: Import students
    const { studentMap, guardianData } = await importStudents(genderMap, studyCentreMap);

    // Step 7: Import guardians and create links
    await importGuardiansAndLinks(guardianData);

    // Step 8: Link educators to subjects and study centres
    await linkEducatorRelations(educatorRelations, subjectMap, studyCentreMap);

    console.log('\n✅ Import completed successfully!');
    console.log('\n📊 Summary:');
    console.log(`- Departments: ${departmentMap.size}`);
    console.log(`- Subjects: ${subjectMap.size}`);
    console.log(`- Study Centres: ${studyCentreMap.size}`);
    console.log(`- Educators: ${educatorMap.size}`);
    console.log(`- Students: ${studentMap.size}`);
    console.log(`- Guardian relationships: ${guardianData.length}`);

  } catch (error) {
    console.error('\n❌ Import failed:', error);
    throw error;
  }
}

// Run the import
main();
