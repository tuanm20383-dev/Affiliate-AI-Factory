-- Aviro — Seed: dữ liệu ban đầu bắt buộc có
-- Chạy SAU migration: mysql -u root -p aviro < database/seeds/initial_data.sql

SET NAMES utf8mb4;

-- ============================================================
-- 10 Workers
-- ============================================================
INSERT IGNORE INTO `workers` (`name`, `status`, `concurrency_limit`) VALUES
  ('crawler',   'idle', 4),
  ('knowledge', 'idle', 3),
  ('script',    'idle', 5),
  ('voice',     'idle', 3),
  ('thumbnail', 'idle', 4),
  ('video',     'idle', 2),
  ('subtitle',  'idle', 3),
  ('seo',       'idle', 5),
  ('publish',   'idle', 4),
  ('analytics', 'idle', 2);

-- ============================================================
-- Settings mặc định
-- ============================================================
INSERT IGNORE INTO `settings` (`key`, `value`, `type`, `group`) VALUES
  ('app.name',                  'Aviro AI Content Factory', 'string',  'general'),
  ('app.language',              'vi',                        'string',  'general'),
  ('app.timezone',              'Asia/Ho_Chi_Minh',          'string',  'general'),
  ('app.maintenance_mode',      'false',                     'boolean', 'general'),
  ('ai.daily_budget_limit',     '5000000',                   'integer', 'ai'),
  ('ai.budget_warning_pct',     '90',                        'integer', 'ai'),
  ('video.default_resolution',  '1920x1080',                 'string',  'video'),
  ('video.default_template',    'intro_outro_v1',            'string',  'video'),
  ('publish.auto_publish',      'false',                     'boolean', 'publish'),
  ('crawl.default_delay_ms',    '500',                       'integer', 'crawl'),
  ('crawl.default_max_pages',   '200',                       'integer', 'crawl');

-- ============================================================
-- Prompts mặc định (theo spec phần 5.6)
-- ============================================================
INSERT IGNORE INTO `prompts` (`worker_name`, `prompt_key`, `system_prompt`, `user_prompt_template`, `variables`, `version`, `is_active`) VALUES

('knowledge', 'knowledge.extract.default',
'Bạn là chuyên gia phân tích tài liệu kỹ thuật. Nhiệm vụ của bạn là tách nội dung thành các đơn vị tri thức có cấu trúc, phù hợp để sinh nội dung marketing và hướng dẫn người dùng.',
'Phân tích tài liệu Markdown sau và trích xuất các đơn vị tri thức theo định dạng JSON:

"""
{{markdown_content}}
"""

Trả về JSON (không có Markdown block) với cấu trúc:
{
  "topics": ["chuỗi chủ đề chính"],
  "headings": ["tiêu đề phần"],
  "faqs": [{"question": "...", "answer": "..."}],
  "code_blocks": ["đoạn code nổi bật"],
  "examples": ["ví dụ thực tế"],
  "summary": "tóm tắt 2-3 câu"
}',
'["markdown_content"]', 1, 1),

('script', 'script.video.default',
'Bạn là chuyên gia viết kịch bản video ngắn (2-5 phút) cho lĩnh vực công nghệ và phần mềm. Giọng văn gần gũi, dễ hiểu nhưng vẫn chuyên sâu. Cấu trúc: Hook (10s) → Vấn đề → Giải pháp → Demo → CTA.',
'Dựa trên nội dung tri thức sau:
"""
{{knowledge_content}}
"""

Viết kịch bản video YouTube bằng ngôn ngữ {{language}}, giọng văn {{tone}}.
Yêu cầu:
- Bắt đầu bằng câu hook thu hút trong 10 giây đầu
- Giải thích rõ ràng, dùng ví dụ thực tế
- Thời lượng ước tính: 3-5 phút khi đọc với tốc độ tự nhiên
{{#if include_affiliate}}
- Kết thúc bằng CTA tự nhiên: {{affiliate_cta}}
{{/if}}

Chỉ trả về nội dung kịch bản, không có chú thích hay metadata.',
'["knowledge_content","language","tone","include_affiliate","affiliate_cta"]', 1, 1),

('script', 'script.blog.default',
'Bạn là chuyên gia viết bài blog SEO cho lĩnh vực công nghệ. Bài viết cần tự nhiên, dễ đọc và tối ưu cho từ khóa tìm kiếm.',
'Dựa trên nội dung tri thức sau:
"""
{{knowledge_content}}
"""

Viết bài blog tiếng {{language}} theo cấu trúc: Tiêu đề (H1) → Mở bài → Nội dung chính (H2/H3) → Kết luận. Giọng văn {{tone}}.
{{#if include_affiliate}}
Tích hợp CTA tự nhiên: {{affiliate_cta}}
{{/if}}',
'["knowledge_content","language","tone","include_affiliate","affiliate_cta"]', 1, 1),

('script', 'script.facebook.default',
'Bạn là chuyên gia viết nội dung Facebook, chuyên về lĩnh vực công nghệ. Nội dung ngắn gọn, có emoji phù hợp, khuyến khích tương tác.',
'Viết 1 bài đăng Facebook bằng tiếng {{language}} dựa trên:
"""
{{knowledge_content}}
"""
Giọng {{tone}}, dài 150-300 từ, kết thúc bằng câu hỏi mời tương tác.
{{#if include_affiliate}}
CTA: {{affiliate_cta}}
{{/if}}',
'["knowledge_content","language","tone","include_affiliate","affiliate_cta"]', 1, 1),

('seo', 'seo.meta.default',
'Bạn là chuyên gia SEO với kinh nghiệm tối ưu hóa nội dung cho Google. Tạo meta data chính xác, hấp dẫn và tối ưu từ khóa.',
'Từ nội dung sau, tạo SEO metadata bằng tiếng {{language}}:
"""
{{content}}
"""

Trả về JSON (không Markdown):
{
  "meta_title": "tiêu đề 55-60 ký tự",
  "meta_description": "mô tả 150-160 ký tự",
  "keywords": ["từ khóa 1", "từ khóa 2", "..."],
  "hashtags": ["#hashtag1", "#hashtag2", "..."],
  "slug": "url-slug-tieng-viet-da-chuyen-ascii"
}',
'["content","language"]', 1, 1);

-- ============================================================
-- Admin user mặc định (đổi mật khẩu ngay sau khi deploy!)
-- password: Admin@2026 (argon2id hash)
-- ============================================================
INSERT IGNORE INTO `users` (`name`, `email`, `password_hash`, `role`, `status`) VALUES
  ('Admin', 'admin@aviro.local',
   '$argon2id$v=19$m=65536,t=4,p=1$placeholder_change_on_first_login',
   'super_admin', 'active');

-- NOTE: Hash trên là placeholder. Khi setup lần đầu, chạy:
-- php -r "echo password_hash('Admin@2026', PASSWORD_ARGON2ID);"
-- rồi UPDATE users SET password_hash = '...' WHERE email = 'admin@aviro.local';
