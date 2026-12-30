import { logger } from '../utils/logger.js';
import { env } from '../config/env.js';
import { isAllowedOrigin } from '../config/cors.js';

/**
 * Maps technical, database, and system errors into clear, polite, human-understandable
 * messages suitable for Chit Fund & FinLend Administrators and Collection Agents.
 */
export function toFriendlyMessage(err, fallback = 'Something went wrong. Please try again.') {
  if (!err) return fallback;

  const msg = String(err.message || '');
  const lower = msg.toLowerCase();
  const code = String(err.code || '').toUpperCase();

  // 1. MySQL Duplicate Entry
  if (code === 'ER_DUP_ENTRY' || lower.includes('er_dup_entry') || lower.includes('duplicate entry')) {
    if (lower.includes('username')) return 'This username is already taken. Please choose a different username.';
    if (lower.includes('phone') || lower.includes('mobile')) return 'This mobile number is already registered.';
    if (lower.includes('receipt_number') || lower.includes('receipt')) return 'This receipt number already exists.';
    return 'This record already exists. Please check the details and try again.';
  }

  // 2. Network / Database Connectivity Errors
  if (
    code === 'ECONNREFUSED' ||
    code === 'PROTOCOL_CONNECTION_LOST' ||
    code === 'ETIMEDOUT' ||
    code === 'ECONNRESET' ||
    code === 'ENOTFOUND' ||
    code === 'EHOSTUNREACH' ||
    lower.includes('econnrefused') ||
    lower.includes('etimedout') ||
    lower.includes('connection lost') ||
    lower.includes('enotfound')
  ) {
    return 'Network connection issue. Please check your internet connection and try again.';
  }

  // 3. Database Schema / Credential / Table / Column Errors — NEVER leak raw SQL names
  if (
    code.startsWith('ER_') ||
    lower.includes("doesn't exist") ||
    lower.includes('does not exist') ||
    lower.includes('unknown column') ||
    lower.includes('unknown table') ||
    lower.includes('unknown database') ||
    lower.includes('access denied for user') ||
    lower.includes('sql syntax') ||
    lower.includes('sqlstate') ||
    lower.includes('mysql') ||
    lower.includes('cloudinary') ||
    lower.includes('api_secret')
  ) {
    return 'Something went wrong while saving or loading data. Please refresh and try again.';
  }

  // 4. Foreign Key / Relational Integrity Errors
  if (code === 'ER_NO_REFERENCED_ROW_2' || lower.includes('foreign key constraint fails')) {
    return 'Selected record could not be found. Please refresh the page and try again.';
  }
  if (code === 'ER_ROW_IS_REFERENCED_2' || lower.includes('cannot delete or update a parent row')) {
    return 'This item cannot be removed because active records depend on it.';
  }

  // 5. Data Length / Format Errors
  if (code === 'ER_DATA_TOO_LONG' || lower.includes('data too long')) {
    return 'One of the entered fields is too long. Please shorten the text.';
  }
  if (code === 'ER_BAD_NULL_ERROR' || lower.includes('cannot be null')) {
    return 'Please fill in all required fields before submitting.';
  }

  // 6. JWT & Authentication Errors
  if (lower.includes('jwt expired') || lower.includes('tokenexpired')) {
    return 'Your session has expired. Please sign in again.';
  }
  if (lower.includes('invalid signature') || lower.includes('jwt malformed')) {
    return 'Your session could not be verified. Please sign in again.';
  }

  // 7. Generic JS/runtime errors — NEVER expose developer error text
  const errName = err.name || '';
  if (
    errName === 'TypeError' ||
    errName === 'ReferenceError' ||
    errName === 'SyntaxError' ||
    lower.includes('typeerror') ||
    lower.includes('referenceerror') ||
    lower.includes('cannot read properties') ||
    lower.includes('is not a function') ||
    lower.includes('is not defined')
  ) {
    return fallback;
  }

  return msg || fallback;
}

export function errorHandler(err, req, res, next) {
  // Always log full technical details on the server for diagnostics
  logger.error('Server Request Error', {
    message: err.message,
    code: err.code,
    stack: err.stack,
    url: req.originalUrl,
    method: req.method,
  });

  const origin = req.headers?.origin;
  if (origin && isAllowedOrigin(origin) && !res.getHeader('Access-Control-Allow-Origin')) {
    res.setHeader('Access-Control-Allow-Origin', origin);
    res.setHeader('Access-Control-Allow-Credentials', 'true');
  }

  const statusCode = err.statusCode || (err.status >= 400 && err.status < 600 ? err.status : 500);
  const friendlyMessage =
    env.NODE_ENV === 'production' && statusCode >= 500
      ? 'An unexpected internal error occurred. Please try again.'
      : toFriendlyMessage(err);

  const response = {
    success: false,
    message: friendlyMessage,
  };

  res.status(statusCode).json(response);
}

