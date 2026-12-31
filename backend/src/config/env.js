import dotenv from 'dotenv';
import { z } from 'zod';
import path from 'path';
import { fileURLToPath } from 'url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

// Always ensure backend/.env is loaded regardless of current working directory
dotenv.config({ path: path.resolve(__dirname, '../../.env') });
dotenv.config();

const envSchema = z.object({
  PORT: z.string().default('5000').transform((val) => parseInt(val, 10)),
  NODE_ENV: z.enum(['development', 'production', 'test']).default('development'),
  FRONTEND_ORIGIN: z.string().default('http://localhost:5173'),

  DB_HOST: z.string().min(1, 'DB_HOST is required in environment configuration'),
  DB_PORT: z.string().default('4000').transform((val) => parseInt(val, 10)),
  DB_NAME: z.string().default('chitfund_db'),
  DB_USER: z.string().min(1, 'DB_USER is required in environment configuration'),
  DB_PASSWORD: z.string().default(''),
  DB_CONNECTION_LIMIT: z.string().default('10').transform((val) => parseInt(val, 10)),
  DB_SSL: z.enum(['true', 'false']).default('true'),
  DB_SSL_CA_PATH: z.string().default('./certs/isrgrootx1 (3).pem'),
  AUTO_MIGRATE: z.enum(['true', 'false']).default('true'),

  JWT_SECRET: z.string().min(16, 'JWT_SECRET (at least 16 characters) is required'),
  JWT_EXPIRES_IN: z.string().default('7d'),
  COOKIE_SECRET: z.string().min(16, 'COOKIE_SECRET (at least 16 characters) is required'),

  BOOTSTRAP_ADMIN_USERNAME: z.string().default('admin'),
  BOOTSTRAP_ADMIN_PASSWORD: z.string().default(''),
  BOOTSTRAP_ADMIN_FULLNAME: z.string().default('Main Administrator'),
  BOOTSTRAP_ADMIN_PHONE: z.string().default('9876543210'),

  CLOUDINARY_URL: z.string().optional().default(''),
  CLOUDINARY_CLOUD_NAME: z.string().optional().default(''),
  CLOUDINARY_API_KEY: z.string().optional().default(''),
  CLOUDINARY_API_SECRET: z.string().optional().default(''),
  CLOUDINARY_FOLDER: z.string().optional().default('chitsys/shared/avatars'),
});

const parsed = envSchema.safeParse(process.env);

if (!parsed.success) {
  console.error('❌ Critical Environment Configuration Error:');
  console.error(parsed.error.format());
  process.exit(1);
}

export const env = parsed.data;
