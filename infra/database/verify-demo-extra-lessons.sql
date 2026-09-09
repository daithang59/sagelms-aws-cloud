-- Quick checks for the supplemental demo lesson seed.

WITH target_courses(course_key) AS (
    SELECT 'spring-boot' FROM course.courses WHERE id = '30000000-0000-0000-0000-000000000001'
    UNION ALL SELECT 'react-lms' FROM course.courses WHERE id = '30000000-0000-0000-0000-000000000002'
    UNION ALL SELECT 'postgres-dev' FROM course.courses WHERE id = '30000000-0000-0000-0000-000000000005'
    UNION ALL SELECT 'docker-compose' FROM course.courses WHERE id = '30000000-0000-0000-0000-000000000006'
    UNION ALL SELECT 'ui-tailwind' FROM course.courses WHERE id = '30000000-0000-0000-0000-000000000007'
    UNION ALL SELECT 'business-analytics' FROM course.courses WHERE id = '30000000-0000-0000-0000-000000000008'
    UNION ALL SELECT 'mobile-product' FROM course.courses WHERE id = '30000000-0000-0000-0000-000000000009'
    UNION ALL SELECT 'marketing-landing' FROM course.courses WHERE id = '30000000-0000-0000-0000-000000000010'
    UNION ALL SELECT 'frontend-performance' FROM course.courses WHERE id = '30000000-0000-0000-0000-000000000013'
    UNION ALL SELECT 'react-admin' FROM course.courses WHERE id = '30000000-0000-0000-0000-000000000014'
    UNION ALL SELECT 'design-systems' FROM course.courses WHERE id = '30000000-0000-0000-0000-000000000015'
    UNION ALL SELECT 'python-data' FROM course.courses WHERE id = '30000000-0000-0000-0000-000000000017'
    UNION ALL SELECT 'ml-product' FROM course.courses WHERE id = '30000000-0000-0000-0000-000000000018'
    UNION ALL SELECT 'sql-reporting' FROM course.courses WHERE id = '30000000-0000-0000-0000-000000000019'
    UNION ALL SELECT 'kubernetes-basics' FROM course.courses WHERE id = '30000000-0000-0000-0000-000000000021'
    UNION ALL SELECT 'cicd-quality' FROM course.courses WHERE id = '30000000-0000-0000-0000-000000000022'
    UNION ALL SELECT 'observability' FROM course.courses WHERE id = '30000000-0000-0000-0000-000000000023'
    UNION ALL SELECT 'cloud-security' FROM course.courses WHERE id = '30000000-0000-0000-0000-000000000024'
    UNION ALL SELECT 'product-discovery' FROM course.courses WHERE id = '30000000-0000-0000-0000-000000000025'
    UNION ALL SELECT 'learning-experience' FROM course.courses WHERE id = '30000000-0000-0000-0000-000000000026'
    UNION ALL SELECT 'saas-marketing' FROM course.courses WHERE id = '30000000-0000-0000-0000-000000000027'
    UNION ALL SELECT 'demo-cloud-native' FROM course.courses WHERE title = 'SageLMS Demo - Cloud Native Java'
)
SELECT 'extra_demo_lessons' AS check_name,
       (SELECT COUNT(*)
        FROM content.lessons
        WHERE id::text LIKE '51000000-0000-0000-0000-0000000000%'
          AND is_deleted = FALSE) AS actual_count,
       COUNT(*) * 3 AS expected_count
FROM target_courses;

SELECT 'extra_lessons_missing_text' AS check_name,
       COUNT(*) AS row_count
FROM content.lessons
WHERE id::text LIKE '51000000-0000-0000-0000-0000000000%'
  AND is_deleted = FALSE
  AND (text_content IS NULL OR length(trim(text_content)) < 80);

SELECT 'extra_lessons_missing_course' AS check_name,
       COUNT(*) AS row_count
FROM content.lessons l
LEFT JOIN course.courses c ON c.id = l.course_id
WHERE l.id::text LIKE '51000000-0000-0000-0000-0000000000%'
  AND l.is_deleted = FALSE
  AND c.id IS NULL;

SELECT 'extra_lessons_missing_instructor' AS check_name,
       COUNT(*) AS row_count
FROM content.lessons l
LEFT JOIN auth.users u ON u.id = l.instructor_id
WHERE l.id::text LIKE '51000000-0000-0000-0000-0000000000%'
  AND l.is_deleted = FALSE
  AND u.id IS NULL;

SELECT c.title,
       COUNT(l.id) FILTER (WHERE l.id::text LIKE '51000000-0000-0000-0000-0000000000%') AS extra_lessons,
       COUNT(l.id) AS total_lessons
FROM course.courses c
JOIN content.lessons l ON l.course_id = c.id AND l.is_deleted = FALSE
WHERE c.status = 'PUBLISHED'
GROUP BY c.title
HAVING COUNT(l.id) FILTER (WHERE l.id::text LIKE '51000000-0000-0000-0000-0000000000%') > 0
ORDER BY c.title;
