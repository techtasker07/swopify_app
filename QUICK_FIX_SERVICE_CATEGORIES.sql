-- =============================================
-- QUICK FIX: Add Service Categories
-- Run this immediately to fix service listing errors
-- =============================================

-- Add service categories to the categories table
INSERT INTO categories (name, description, sort_order) VALUES
('Home Services', 'Cleaning, repairs, maintenance, plumbing, electrical work', 13),
('Professional Services', 'Consulting, accounting, legal, business advisory', 14),
('Creative Services', 'Design, photography, videography, content creation', 15),
('Tutoring & Education', 'Teaching, tutoring, training, workshops', 16),
('Health & Wellness', 'Fitness training, massage, therapy, wellness coaching', 17),
('Tech Support', 'IT support, software development, web design, tech consulting', 18),
('Transportation', 'Delivery, moving, logistics, ride services', 19),
('Event Services', 'Event planning, catering, entertainment, venue setup', 20),
('Pet Services', 'Pet sitting, grooming, walking, veterinary', 21),
('Beauty Services', 'Hair styling, makeup, nails, spa treatments', 22),
('Food Services', 'Catering, meal prep, baking, cooking classes', 23),
('Construction & Trades', 'Building, carpentry, painting, renovation', 24),
('Marketing & Advertising', 'Social media management, branding, advertising campaigns', 25),
('Writing & Translation', 'Content writing, copywriting, editing, translation', 26),
('Other Services', 'Miscellaneous services not fitting other categories', 27)
ON CONFLICT (name) DO NOTHING;

-- Verify the categories were added
SELECT name, description, sort_order 
FROM categories 
WHERE sort_order >= 13 
ORDER BY sort_order;