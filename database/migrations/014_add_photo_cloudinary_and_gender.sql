-- Migration 014: Support Cloudinary photo CDN URLs (MEDIUMTEXT headroom) and gender metadata
-- Applies cleanly on TiDB Serverless & MySQL-compatible engines.

ALTER TABLE `interest_customers`
MODIFY COLUMN `photo_url` MEDIUMTEXT NULL;

ALTER TABLE `interest_customers`
ADD COLUMN IF NOT EXISTS `gender` VARCHAR(16) NULL AFTER `photo_url`;

ALTER TABLE `members`
ADD COLUMN IF NOT EXISTS `photo_url` MEDIUMTEXT NULL AFTER `kyc_number`;

ALTER TABLE `members`
ADD COLUMN IF NOT EXISTS `gender` VARCHAR(16) NULL AFTER `photo_url`;

ALTER TABLE `users`
ADD COLUMN IF NOT EXISTS `photo_url` MEDIUMTEXT NULL AFTER `phone`;

ALTER TABLE `users`
ADD COLUMN IF NOT EXISTS `gender` VARCHAR(16) NULL AFTER `photo_url`;
