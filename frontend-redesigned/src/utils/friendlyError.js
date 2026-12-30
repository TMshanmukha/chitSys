/**
 * friendlyError.js
 * 
 * Formats server responses, network errors, and technical exceptions into
 * clear, polite, understandable messages suitable for Chit Fund Admins and Field Agents.
 */

export function getFriendlyErrorMessage(error, defaultFallback = 'Something went wrong. Please try again.') {
  if (!error) return defaultFallback;

  // 1. Offline / Network / Server Unreachable
  if (
    (typeof navigator !== 'undefined' && navigator.onLine === false) ||
    error.code === 'ERR_NETWORK' ||
    error.code === 'ECONNREFUSED' ||
    error.message?.toLowerCase().includes('network error') ||
    error.message?.toLowerCase().includes('failed to fetch') ||
    error.message?.toLowerCase().includes('err_internet_disconnected')
  ) {
    return 'Network issue. Please check your internet connection and try again.';
  }

  // 2. Timeout
  if (error.code === 'ECONNABORTED' || error.message?.toLowerCase().includes('timeout')) {
    return 'Connection timed out. Please check your network and try again.';
  }

  // 3. String error
  if (typeof error === 'string') {
    return cleanMessageString(error, defaultFallback);
  }

  // 4. Structured backend error
  const serverMsg = error.response?.data?.message || error.response?.data?.error;
  if (serverMsg && typeof serverMsg === 'string') {
    return cleanMessageString(serverMsg, defaultFallback);
  }

  // 5. HTTP Status fallbacks
  const status = error.response?.status;
  if (status === 400) return 'Please check the entered details and try again.';
  if (status === 401) return 'Session expired or invalid credentials. Please sign in again.';
  if (status === 403) return 'You do not have permission for this action.';
  if (status === 404) return 'Requested information could not be found.';
  if (status === 409) return 'This record already exists. Please check and try again.';
  if (status === 429) return 'Too many requests. Please wait a moment and try again.';
  if (status >= 500) return defaultFallback;

  // 6. JS error fallback
  if (error.message) {
    return cleanMessageString(error.message, defaultFallback);
  }

  return defaultFallback;
}

/**
 * Filter out database, SQL, stack, and technical terms so users only see plain language
 */
function cleanMessageString(msg, defaultFallback = 'Something went wrong. Please try again.') {
  if (!msg || typeof msg !== 'string') return defaultFallback;

  const lower = msg.toLowerCase();

  // Duplicate records
  if (lower.includes('er_dup_entry') || lower.includes('duplicate entry')) {
    if (lower.includes('username')) return 'This username is already taken. Please choose another.';
    if (lower.includes('phone') || lower.includes('mobile')) return 'This mobile number is already registered.';
    return 'This record already exists. Please check the details.';
  }

  // Network / Connectivity
  if (
    lower.includes('econnrefused') ||
    lower.includes('etimedout') ||
    lower.includes('enotfound') ||
    lower.includes('protocol_connection_lost') ||
    lower.includes('network error') ||
    lower.includes('failed to fetch')
  ) {
    return 'Network issue. Please check your internet connection and try again.';
  }

  // Foreign key / missing linked record
  if (lower.includes('foreign key constraint fails') || lower.includes('referenced row')) {
    return 'Selected record was updated or removed. Please refresh and try again.';
  }

  // Auth / Token
  if (lower.includes('jwt expired') || lower.includes('tokenexpired') || lower.includes('request failed with status code 401')) {
    return 'Your session has expired. Please sign in again.';
  }
  if (lower.includes('jwt malformed') || lower.includes('invalid signature')) {
    return 'Your session could not be verified. Please sign in again.';
  }
  if (lower.includes('request failed with status code 403')) {
    return 'You do not have permission for this action.';
  }

  // Technical DB / Table / Column / Stack / Cloudinary / Axios errors — hide raw text completely
  if (
    lower.includes("doesn't exist") ||
    lower.includes('does not exist') ||
    lower.includes('er_no_such_table') ||
    lower.includes('er_bad_field_error') ||
    lower.includes('unknown column') ||
    lower.includes('unknown table') ||
    lower.includes('unknown database') ||
    lower.includes('sqlstate') ||
    lower.includes('sql syntax') ||
    lower.includes('chitfund_db') ||
    lower.includes('select ') ||
    lower.includes('insert into') ||
    lower.includes('cloudinary') ||
    lower.includes('api_secret') ||
    lower.includes('axioserror') ||
    lower.includes('status code 5') ||
    lower.includes('typeerror') ||
    lower.includes('referenceerror') ||
    lower.includes('syntaxerror') ||
    lower.includes('cannot read properties') ||
    lower.includes('is not a function')
  ) {
    return defaultFallback;
  }

  return msg;
}
