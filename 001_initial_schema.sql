-- Aviro AI Content Factory — Migration 001: Initial Schema
-- Engine: MySQL 8+, charset utf8mb4_unicode_ci
-- Chạy: mysql -u root -p aviro < database/migrations/001_initial_schema.sql

SET NAMES utf8mb4;
SET FOREIGN_KEY_CHECKS = 0;

-- ============================================================
-- Nhóm: Người dùng & Phân quyền
-- ============================================================
CREATE TABLE IF NOT EXISTS `users` (
  `id`              BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `name`            VARCHAR(150) NOT NULL,
  `email`           VARCHAR(150) NOT NULL,
  `password_hash`   VARCHAR(255) NOT NULL,
  `role`            ENUM('super_admin','admin','editor','viewer','api_client') NOT NULL DEFAULT 'viewer',
  `avatar`          VARCHAR(255) DEFAULT NULL,
  `status`          ENUM('active','suspended') NOT NULL DEFAULT 'active',
  `last_login_at`   TIMESTAMP NULL DEFAULT NULL,
  `deleted_at`      TIMESTAMP NULL DEFAULT NULL,
  `created_at`      TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at`      TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_users_email` (`email`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `api_tokens` (
  `id`            BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `user_id`       BIGINT UNSIGNED NOT NULL,
  `token_hash`    VARCHAR(255) NOT NULL,
  `name`          VARCHAR(100) NOT NULL,
  `scopes`        JSON DEFAULT NULL,
  `expires_at`    TIMESTAMP NULL DEFAULT NULL,
  `last_used_at`  TIMESTAMP NULL DEFAULT NULL,
  `created_at`    TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `fk_api_tokens_user` (`user_id`),
  CONSTRAINT `fk_api_tokens_user` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `audit_logs` (
  `id`          BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `user_id`     BIGINT UNSIGNED DEFAULT NULL,
  `action`      VARCHAR(100) NOT NULL,
  `entity_type` VARCHAR(50) DEFAULT NULL,
  `entity_id`   BIGINT UNSIGNED DEFAULT NULL,
  `ip_address`  VARCHAR(45) NOT NULL DEFAULT '',
  `meta`        JSON DEFAULT NULL,
  `created_at`  TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `idx_audit_user` (`user_id`),
  KEY `idx_audit_action` (`action`),
  KEY `idx_audit_created` (`created_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ============================================================
-- Nhóm: Tài liệu nguồn & Tri thức
-- ============================================================
CREATE TABLE IF NOT EXISTS `documents` (
  `id`              BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `source_url`      VARCHAR(500) NOT NULL,
  `domain`          VARCHAR(255) NOT NULL DEFAULT '',
  `title`           VARCHAR(255) DEFAULT NULL,
  `crawl_strategy`  ENUM('sitemap','menu','recursive') NOT NULL DEFAULT 'sitemap',
  `status`          ENUM('pending','crawling','completed','failed') NOT NULL DEFAULT 'pending',
  `total_pages`     INT NOT NULL DEFAULT 0,
  `crawled_pages`   INT NOT NULL DEFAULT 0,
  `language`        VARCHAR(10) NOT NULL DEFAULT 'vi',
  `version`         VARCHAR(50) DEFAULT NULL,
  `created_at`      TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at`      TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `document_pages` (
  `id`               BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `document_id`      BIGINT UNSIGNED NOT NULL,
  `url`              VARCHAR(500) NOT NULL,
  `html_path`        VARCHAR(255) DEFAULT NULL,
  `markdown_path`    VARCHAR(255) DEFAULT NULL,
  `markdown_content` MEDIUMTEXT DEFAULT NULL,
  `hash`             VARCHAR(64) DEFAULT NULL,
  `status`           ENUM('pending','done','failed') NOT NULL DEFAULT 'pending',
  `created_at`       TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at`       TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `fk_doc_pages_doc` (`document_id`),
  KEY `idx_doc_page_url` (`document_id`, `url`(191)),
  CONSTRAINT `fk_doc_pages_doc` FOREIGN KEY (`document_id`) REFERENCES `documents` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `knowledge` (
  `id`               BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `document_page_id` BIGINT UNSIGNED NOT NULL,
  `type`             ENUM('topic','heading','faq','code','example','summary') NOT NULL DEFAULT 'topic',
  `content`          MEDIUMTEXT NOT NULL,
  `tags`             JSON DEFAULT NULL,
  `category`         VARCHAR(100) DEFAULT NULL,
  `embedding_vector` JSON DEFAULT NULL,
  `created_at`       TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at`       TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `fk_knowledge_page` (`document_page_id`),
  KEY `idx_knowledge_type` (`type`),
  CONSTRAINT `fk_knowledge_page` FOREIGN KEY (`document_page_id`) REFERENCES `document_pages` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ============================================================
-- Nhóm: Queue & Worker
-- ============================================================
CREATE TABLE IF NOT EXISTS `workers` (
  `id`                 BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `name`               VARCHAR(50) NOT NULL,
  `status`             ENUM('idle','busy','disabled','error') NOT NULL DEFAULT 'idle',
  `last_heartbeat_at`  TIMESTAMP NULL DEFAULT NULL,
  `concurrency_limit`  INT NOT NULL DEFAULT 1,
  `created_at`         TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at`         TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_worker_name` (`name`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `jobs` (
  `id`            BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `type`          VARCHAR(50) NOT NULL,
  `status`        ENUM('pending','running','completed','failed','retry') NOT NULL DEFAULT 'pending',
  `priority`      TINYINT NOT NULL DEFAULT 3,
  `payload`       JSON NOT NULL,
  `result`        JSON DEFAULT NULL,
  `worker`        VARCHAR(50) NOT NULL DEFAULT '',
  `retry_count`   INT NOT NULL DEFAULT 0,
  `max_retries`   INT NOT NULL DEFAULT 3,
  `error_message` TEXT DEFAULT NULL,
  `parent_job_id` BIGINT UNSIGNED DEFAULT NULL,
  `started_at`    TIMESTAMP NULL DEFAULT NULL,
  `finished_at`   TIMESTAMP NULL DEFAULT NULL,
  `created_at`    TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at`    TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `idx_jobs_queue` (`status`, `priority`, `created_at`),
  KEY `idx_jobs_type` (`type`),
  KEY `idx_jobs_worker` (`worker`),
  KEY `fk_jobs_parent` (`parent_job_id`),
  CONSTRAINT `fk_jobs_parent` FOREIGN KEY (`parent_job_id`) REFERENCES `jobs` (`id`) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ============================================================
-- Nhóm: Nội dung sinh ra
-- ============================================================
CREATE TABLE IF NOT EXISTS `scripts` (
  `id`         BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `job_id`     BIGINT UNSIGNED NOT NULL,
  `platform`   ENUM('video','facebook','instagram','telegram','linkedin','email') NOT NULL DEFAULT 'video',
  `content`    MEDIUMTEXT NOT NULL,
  `cta_text`   VARCHAR(500) DEFAULT NULL,
  `status`     ENUM('draft','review','approved') NOT NULL DEFAULT 'draft',
  `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `fk_scripts_job` (`job_id`),
  CONSTRAINT `fk_scripts_job` FOREIGN KEY (`job_id`) REFERENCES `jobs` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `voices` (
  `id`               BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `script_id`        BIGINT UNSIGNED NOT NULL,
  `provider`         VARCHAR(50) NOT NULL,
  `voice_name`       VARCHAR(100) NOT NULL DEFAULT '',
  `file_path`        VARCHAR(255) NOT NULL DEFAULT '',
  `duration_seconds` FLOAT DEFAULT NULL,
  `status`           ENUM('pending','done','failed') NOT NULL DEFAULT 'pending',
  `created_at`       TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at`       TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `fk_voices_script` (`script_id`),
  CONSTRAINT `fk_voices_script` FOREIGN KEY (`script_id`) REFERENCES `scripts` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `subtitles` (
  `id`         BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `voice_id`   BIGINT UNSIGNED NOT NULL,
  `format`     ENUM('srt','vtt','ass') NOT NULL DEFAULT 'srt',
  `file_path`  VARCHAR(255) NOT NULL,
  `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `fk_subtitles_voice` (`voice_id`),
  CONSTRAINT `fk_subtitles_voice` FOREIGN KEY (`voice_id`) REFERENCES `voices` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `thumbnails` (
  `id`           BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `job_id`       BIGINT UNSIGNED NOT NULL,
  `title_text`   VARCHAR(255) DEFAULT NULL,
  `template`     VARCHAR(100) DEFAULT NULL,
  `file_path`    VARCHAR(255) NOT NULL,
  `created_at`   TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `fk_thumbnails_job` (`job_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `articles` (
  `id`               BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `job_id`           BIGINT UNSIGNED NOT NULL,
  `knowledge_id`     BIGINT UNSIGNED DEFAULT NULL,
  `title`            VARCHAR(255) NOT NULL DEFAULT '',
  `slug`             VARCHAR(255) NOT NULL DEFAULT '',
  `content_markdown` MEDIUMTEXT,
  `content_html`     MEDIUMTEXT,
  `seo_meta_id`      BIGINT UNSIGNED DEFAULT NULL,
  `status`           ENUM('draft','review','approved','published') NOT NULL DEFAULT 'draft',
  `language`         VARCHAR(10) NOT NULL DEFAULT 'vi',
  `created_at`       TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at`       TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_article_slug` (`slug`),
  KEY `fk_articles_job` (`job_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `videos` (
  `id`               BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `job_id`           BIGINT UNSIGNED NOT NULL,
  `script_id`        BIGINT UNSIGNED NOT NULL,
  `voice_id`         BIGINT UNSIGNED NOT NULL,
  `subtitle_id`      BIGINT UNSIGNED DEFAULT NULL,
  `thumbnail_id`     BIGINT UNSIGNED DEFAULT NULL,
  `file_path`        VARCHAR(255) NOT NULL DEFAULT '',
  `duration_seconds` FLOAT DEFAULT NULL,
  `resolution`       VARCHAR(20) DEFAULT '1920x1080',
  `status`           ENUM('rendering','done','failed') NOT NULL DEFAULT 'rendering',
  `created_at`       TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at`       TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `seo_meta` (
  `id`               BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `entity_type`      ENUM('article','video') NOT NULL,
  `entity_id`        BIGINT UNSIGNED NOT NULL,
  `meta_title`       VARCHAR(255) DEFAULT NULL,
  `meta_description` VARCHAR(500) DEFAULT NULL,
  `keywords`         JSON DEFAULT NULL,
  `hashtags`         JSON DEFAULT NULL,
  `slug`             VARCHAR(255) DEFAULT NULL,
  `og_image_path`    VARCHAR(255) DEFAULT NULL,
  `created_at`       TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at`       TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `idx_seo_entity` (`entity_type`, `entity_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ============================================================
-- Nhóm: Publish & Đa nền tảng
-- ============================================================
CREATE TABLE IF NOT EXISTS `platform_credentials` (
  `id`           BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `platform`     VARCHAR(50) NOT NULL,
  `account_name` VARCHAR(150) NOT NULL,
  `credentials`  JSON NOT NULL,
  `status`       ENUM('active','expired','revoked') NOT NULL DEFAULT 'active',
  `created_at`   TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at`   TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `publish_logs` (
  `id`               BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `entity_type`      ENUM('article','video','script') NOT NULL,
  `entity_id`        BIGINT UNSIGNED NOT NULL,
  `platform`         ENUM('youtube','facebook','instagram','telegram','wordpress','blogger','medium') NOT NULL,
  `platform_post_id` VARCHAR(255) DEFAULT NULL,
  `platform_url`     VARCHAR(500) DEFAULT NULL,
  `status`           ENUM('pending','published','failed') NOT NULL DEFAULT 'pending',
  `error_message`    TEXT DEFAULT NULL,
  `published_at`     TIMESTAMP NULL DEFAULT NULL,
  `created_at`       TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `idx_publish_entity` (`entity_type`, `entity_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ============================================================
-- Nhóm: Affiliate
-- ============================================================
CREATE TABLE IF NOT EXISTS `affiliate_links` (
  `id`           BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `name`         VARCHAR(150) NOT NULL,
  `platform`     ENUM('amazon','shopee','tiktok_shop','temu','hosting','ai_saas','vps','other') NOT NULL DEFAULT 'other',
  `original_url` VARCHAR(500) NOT NULL,
  `tracking_url` VARCHAR(500) NOT NULL,
  `tracking_id`  VARCHAR(100) DEFAULT NULL,
  `cta_text`     VARCHAR(255) DEFAULT NULL,
  `priority`     TINYINT NOT NULL DEFAULT 3,
  `category`     VARCHAR(100) DEFAULT NULL,
  `status`       ENUM('active','paused','expired') NOT NULL DEFAULT 'active',
  `created_at`   TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at`   TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `affiliate_clicks` (
  `id`                BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `affiliate_link_id` BIGINT UNSIGNED NOT NULL,
  `entity_type`       ENUM('article','video') DEFAULT NULL,
  `entity_id`         BIGINT UNSIGNED DEFAULT NULL,
  `ip_address`        VARCHAR(45) NOT NULL,
  `user_agent`        VARCHAR(255) DEFAULT NULL,
  `referrer`          VARCHAR(500) DEFAULT NULL,
  `clicked_at`        TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `fk_clicks_link` (`affiliate_link_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `affiliate_revenue` (
  `id`                BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `affiliate_link_id` BIGINT UNSIGNED NOT NULL,
  `amount`            DECIMAL(12,2) NOT NULL DEFAULT 0,
  `currency`          VARCHAR(10) NOT NULL DEFAULT 'VND',
  `source`            VARCHAR(100) DEFAULT NULL,
  `recorded_at`       DATE NOT NULL,
  `created_at`        TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `idx_revenue_date` (`recorded_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ============================================================
-- Nhóm: Analytics
-- ============================================================
CREATE TABLE IF NOT EXISTS `analytics` (
  `id`                  BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `entity_type`         ENUM('article','video','post') NOT NULL,
  `entity_id`           BIGINT UNSIGNED NOT NULL,
  `platform`            VARCHAR(50) NOT NULL,
  `views`               BIGINT NOT NULL DEFAULT 0,
  `clicks`              BIGINT NOT NULL DEFAULT 0,
  `ctr`                 DECIMAL(5,2) NOT NULL DEFAULT 0,
  `watch_time_seconds`  BIGINT DEFAULT NULL,
  `recorded_date`       DATE NOT NULL,
  `created_at`          TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_analytics_entity_date` (`entity_type`, `entity_id`, `platform`, `recorded_date`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ============================================================
-- Nhóm: Cấu hình hệ thống
-- ============================================================
CREATE TABLE IF NOT EXISTS `providers` (
  `id`                  BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `name`                VARCHAR(50) NOT NULL,
  `type`                ENUM('text','voice','image','video') NOT NULL DEFAULT 'text',
  `api_endpoint`        VARCHAR(255) NOT NULL,
  `api_key_encrypted`   TEXT NOT NULL,
  `model_name`          VARCHAR(100) NOT NULL,
  `is_default`          TINYINT(1) NOT NULL DEFAULT 0,
  `status`              ENUM('active','inactive') NOT NULL DEFAULT 'active',
  `cost_per_1k_tokens`  DECIMAL(10,4) DEFAULT NULL,
  `created_at`          TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at`          TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `idx_provider_type` (`type`, `is_default`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `prompts` (
  `id`                    BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `worker_name`           VARCHAR(50) NOT NULL,
  `prompt_key`            VARCHAR(100) NOT NULL,
  `system_prompt`         MEDIUMTEXT NOT NULL,
  `user_prompt_template`  MEDIUMTEXT NOT NULL,
  `variables`             JSON DEFAULT NULL,
  `version`               INT NOT NULL DEFAULT 1,
  `is_active`             TINYINT(1) NOT NULL DEFAULT 1,
  `created_at`            TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at`            TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_prompt_key` (`prompt_key`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `prompt_versions` (
  `id`                   BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `prompt_id`            BIGINT UNSIGNED NOT NULL,
  `version`              INT NOT NULL,
  `system_prompt`        MEDIUMTEXT NOT NULL,
  `user_prompt_template` MEDIUMTEXT NOT NULL,
  `created_by`           BIGINT UNSIGNED DEFAULT NULL,
  `created_at`           TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `fk_pv_prompt` (`prompt_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `settings` (
  `id`         BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `key`        VARCHAR(100) NOT NULL,
  `value`      TEXT NOT NULL,
  `type`       ENUM('string','json','boolean','integer') NOT NULL DEFAULT 'string',
  `group`      VARCHAR(50) NOT NULL DEFAULT 'general',
  `updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_settings_key` (`key`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `workflows` (
  `id`             BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `name`           VARCHAR(150) NOT NULL,
  `description`    TEXT DEFAULT NULL,
  `graph_json`     JSON NOT NULL,
  `is_active`      TINYINT(1) NOT NULL DEFAULT 1,
  `trigger_type`   ENUM('manual','schedule','webhook') NOT NULL DEFAULT 'manual',
  `schedule_cron`  VARCHAR(50) DEFAULT NULL,
  `created_by`     BIGINT UNSIGNED DEFAULT NULL,
  `created_at`     TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at`     TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `workflow_runs` (
  `id`            BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `workflow_id`   BIGINT UNSIGNED NOT NULL,
  `status`        ENUM('running','completed','failed') NOT NULL DEFAULT 'running',
  `input_payload` JSON DEFAULT NULL,
  `started_at`    TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `finished_at`   TIMESTAMP NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `fk_wr_workflow` (`workflow_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Track migration đã chạy
CREATE TABLE IF NOT EXISTS `schema_migrations` (
  `version`    VARCHAR(100) NOT NULL,
  `applied_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`version`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

INSERT IGNORE INTO `schema_migrations` (`version`) VALUES ('001_initial_schema');

SET FOREIGN_KEY_CHECKS = 1;
