-- =============================================
-- Listings Categorization Enhancement Migration
-- Adds proper category and subcategory structure
-- =============================================

-- Add subcategory column for better categorization
ALTER TABLE listings ADD COLUMN  subcategory VARCHAR(100);

-- Add main_category column to distinguish between Physical Items and Services
ALTER TABLE listings ADD COLUMN  main_category VARCHAR(50);

-- Update existing listings to set main_category based on type
UPDATE listings 
SET main_category = CASE 
    WHEN type = 'service' THEN 'Service'
    ELSE 'Physical Item'
END
WHERE main_category IS NULL;

-- Set default business_type for existing service listings
UPDATE listings 
SET business_type = 'P2P'
WHERE type = 'service' AND business_type IS NULL;

-- Add constraints for the new columns
ALTER TABLE listings ADD CONSTRAINT  valid_main_category 
CHECK (main_category IS NULL OR main_category IN ('Physical Item', 'Service'));

-- Create indexes for better query performance
CREATE INDEX  idx_listings_main_category ON listings(main_category);
CREATE INDEX  idx_listings_subcategory ON listings(subcategory);
CREATE INDEX  idx_listings_type_category ON listings(type, category);

-- =============================================
-- Physical Item Categories and Subcategories
-- =============================================

-- Update existing physical item listings with proper subcategories
UPDATE listings 
SET subcategory = CASE 
    WHEN category LIKE '%Electronics%' OR category LIKE '%Tech%' THEN 'Electronics & Tech'
    WHEN category LIKE '%Fashion%' OR category LIKE '%Clothing%' OR category LIKE '%Apparel%' THEN 'Fashion & Apparel'
    WHEN category LIKE '%Home%' OR category LIKE '%Furniture%' OR category LIKE '%Decor%' THEN 'Home & Garden'
    WHEN category LIKE '%Sports%' OR category LIKE '%Fitness%' OR category LIKE '%Outdoor%' THEN 'Sports & Outdoors'
    WHEN category LIKE '%Books%' OR category LIKE '%Media%' OR category LIKE '%Entertainment%' THEN 'Books & Media'
    WHEN category LIKE '%Toys%' OR category LIKE '%Games%' OR category LIKE '%Kids%' THEN 'Toys & Games'
    WHEN category LIKE '%Beauty%' OR category LIKE '%Health%' OR category LIKE '%Personal%' THEN 'Health & Beauty'
    WHEN category LIKE '%Auto%' OR category LIKE '%Vehicle%' OR category LIKE '%Car%' THEN 'Automotive'
    WHEN category LIKE '%Tools%' OR category LIKE '%Hardware%' OR category LIKE '%Industrial%' THEN 'Tools & Hardware'
    WHEN category LIKE '%Art%' OR category LIKE '%Craft%' OR category LIKE '%Collectible%' THEN 'Arts & Crafts'
    ELSE 'Other'
END
WHERE type != 'service' AND subcategory IS NULL;

-- =============================================
-- Service Categories and Subcategories
-- =============================================

-- Update existing service listings with proper subcategories
UPDATE listings 
SET subcategory = CASE 
    WHEN category LIKE '%Tech%' OR category LIKE '%IT%' OR category LIKE '%Software%' OR category LIKE '%Web%' THEN 'Technology & IT'
    WHEN category LIKE '%Home%' OR category LIKE '%Repair%' OR category LIKE '%Maintenance%' OR category LIKE '%Cleaning%' THEN 'Home Services'
    WHEN category LIKE '%Business%' OR category LIKE '%Professional%' OR category LIKE '%Consulting%' THEN 'Business Services'
    WHEN category LIKE '%Creative%' OR category LIKE '%Design%' OR category LIKE '%Marketing%' OR category LIKE '%Content%' THEN 'Creative Services'
    WHEN category LIKE '%Education%' OR category LIKE '%Tutoring%' OR category LIKE '%Training%' OR category LIKE '%Teaching%' THEN 'Education & Training'
    WHEN category LIKE '%Health%' OR category LIKE '%Wellness%' OR category LIKE '%Fitness%' OR category LIKE '%Medical%' THEN 'Health & Wellness'
    WHEN category LIKE '%Legal%' OR category LIKE '%Financial%' OR category LIKE '%Accounting%' THEN 'Legal & Financial'
    WHEN category LIKE '%Transport%' OR category LIKE '%Delivery%' OR category LIKE '%Moving%' OR category LIKE '%Logistics%' THEN 'Transportation'
    WHEN category LIKE '%Event%' OR category LIKE '%Wedding%' OR category LIKE '%Party%' OR category LIKE '%Catering%' THEN 'Events & Entertainment'
    WHEN category LIKE '%Personal%' OR category LIKE '%Lifestyle%' OR category LIKE '%Beauty%' THEN 'Personal Services'
    ELSE 'Other Services'
END
WHERE type = 'service' AND subcategory IS NULL;

-- =============================================
-- Verification Query
-- =============================================

-- Check the updated structure
SELECT 
    main_category,
    subcategory,
    business_type,
    COUNT(*) as listing_count
FROM listings 
GROUP BY main_category, subcategory, business_type
ORDER BY main_category, subcategory, business_type;

-- =============================================
-- Migration Complete
-- =============================================

-- Vacuum and analyze for optimal performance
VACUUM ANALYZE listings;