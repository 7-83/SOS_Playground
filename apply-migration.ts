import { readFileSync } from 'fs';
import { join } from 'path';

const migrationSQL = readFileSync(join(__dirname, 'migrations', '001_phase_0_core_schema.sql'), 'utf-8');

console.log('Migration SQL loaded. Apply this to your Supabase database using the Supabase SQL Editor or psql:');
console.log('\nMigration content:\n');
console.log(migrationSQL);
