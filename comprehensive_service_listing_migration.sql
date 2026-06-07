-- =============================================
-- Comprehensive Service Listing Migration
-- Ensures all service-related columns and constraints exist
-- =============================================

-- Add core service columns
ALTER TABLE listings ADD COLUMN IF NOT EXISTS duration_hours DECIMAL(6,2);
ALTER TABLE listings ADD COLUMN IF NOT EXISTS time_period VARCHAR(20);
ALTER TABLE listings ADD COLUMN IF NOT EXISTS availability_schedule JSONB;

-- Add enhanced service columns
ALTER TABLE listings ADD COLUMN IF NOT EXISTS service_type VARCHAR(50);
ALTER TABLE listings ADD COLUMN IF NOT EXISTS min_duration DECIMAL(6,2);
ALTER TABLE listings ADD COLUMN IF NOT EXISTS max_duration DECIMAL(6,2);
ALTER TABLE listings ADD COLUMN IF NOT EXISTS service_radius INTEGER;
ALTER TABLE listings ADD COLUMN IF NOT EXISTS requires_license BOOLEAN DEFAULT FALSE;
ALTER TABLE listings ADD COLUMN IF NOT EXISTS insurance_required BOOLEAN DEFAULT FALSE;
ALTER TABLE listings ADD COLUMN IF NOT EXISTS equipment_provided BOOLEAN DEFAULT FALSE;
ALTER TABLE listings ADD COLUMN IF NOT EXISTS materials_included BOOLEAN DEFAULT FALSE;

-- Add business type column for B2B vs P2P services
ALTER TABLE listings ADD COLUMN IF NOT EXISTS business_type VARCHAR(20) DEFAULT 'P2P';

-- Add constraints with proper error handling
DO $$ 
BEGIN
    -- Duration hours constraint
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.table_constraints 
        WHERE constraint_name = 'valid_duration_hours' 
        AND table_name = 'listings'
    ) THEN
        ALTER TABLE listings ADD CONSTRAINT valid_duration_hours 
        CHECK (duration_hours IS NULL OR duration_hours > 0);
    END IF;

    -- Time period constraint
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.table_constraints 
        WHERE constraint_name = 'valid_time_period' 
        AND table_name = 'listings'
    ) THEN
        ALTER TABLE listings ADD CONSTRAINT valid_time_period 
        CHECK (time_period IS NULL OR time_period IN ('hourly', 'daily', 'weekly', 'monthly', 'project', 'custom'));
    END IF;

    -- Service type constraint
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.table_constraints 
        WHERE constraint_name = 'valid_service_type' 
        AND table_name = 'listings'
    ) THEN
        ALTER TABLE listings ADD CONSTRAINT valid_service_type 
        CHECK (service_type IS NULL OR service_type IN ('one_time', 'recurring', 'project_based'));
    END IF;

    -- Min duration constraint
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.table_constraints 
        WHERE constraint_name = 'valid_min_duration' 
        AND table_name = 'listings'
    ) THEN
        ALTER TABLE listings ADD CONSTRAINT valid_min_duration 
        CHECK (min_duration IS NULL OR min_duration > 0);
    END IF;

    -- Max duration constraint
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.table_constraints 
        WHERE constraint_name = 'valid_max_duration' 
        AND table_name = 'listings'
    ) THEN
        ALTER TABLE listings ADD CONSTRAINT valid_max_duration 
        CHECK (max_duration IS NULL OR max_duration > 0);
    END IF;

    -- Service radius constraint
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.table_constraints 
        WHERE constraint_name = 'valid_service_radius' 
        AND table_name = 'listings'
    ) THEN
        ALTER TABLE listings ADD CONSTRAINT valid_service_radius 
        CHECK (service_radius IS NULL OR service_radius > 0);
    END IF;

    -- Business type constraint
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.table_constraints 
        WHERE constraint_name = 'valid_business_type' 
        AND table_name = 'listings'
    ) THEN
        ALTER TABLE listings ADD CONSTRAINT valid_business_type 
        CHECK (business_type IS NULL OR business_type IN ('P2P', 'B2B', 'individual', 'small_business', 'enterprise'));
    END IF;

END $$;

-- Add indexes for better performance
CREATE INDEX IF NOT EXISTS idx_listings_service_type ON listings(service_type) WHERE service_type IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_listings_duration_hours ON listings(duration_hours) WHERE duration_hours IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_listings_business_type ON listings(business_type) WHERE business_type IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_listings_service_radius ON listings(service_radius) WHERE service_radius IS NOT NULL;

-- Add comments for documentation
COMMENT ON COLUMN listings.duration_hours IS 'Duration in hours for service listings';
COMMENT ON COLUMN listings.time_period IS 'Time period type for service pricing (hourly, daily, etc.)';
COMMENT ON COLUMN listings.availability_schedule IS 'Complex schedule data for service availability';
COMMENT ON COLUMN listings.service_type IS 'Type of service: one_time, recurring, or project_based';
COMMENT ON COLUMN listings.min_duration IS 'Minimum service duration in hours';
COMMENT ON COLUMN listings.max_duration IS 'Maximum service duration in hours';
COMMENT ON COLUMN listings.service_radius IS 'Service radius in kilometers';
COMMENT ON COLUMN listings.business_type IS 'Business type: P2P, B2B, individual, small_business, or enterprise';
COMMENT ON COLUMN listings.requires_license IS 'Whether the service requires a license';
COMMENT ON COLUMN listings.insurance_required IS 'Whether insurance is required for the service';
COMMENT ON COLUMN listings.equipment_provided IS 'Whether equipment is provided by the service provider';
COMMENT ON COLUMN listings.materials_included IS 'Whether materials are included in the service';

-- Update existing service listings to have proper defaults
UPDATE listings 
SET business_type = 'P2P' 
WHERE type = 'service' AND business_type IS NULL;

UPDATE listings 
SET service_type = 'one_time' 
WHERE type = 'service' AND service_type IS NULL;

-- Verify the migration
SELECT 
    'Migration completed successfully. Service columns added:' as status;

SELECT 
    column_name, 
    data_type, 
    is_nullable,
    column_default
FROM information_schema.columns 
WHERE table_name = 'listings' 
AND column_name IN (
    'duration_hours', 
    'time_period', 
    'availability_schedule',
    'service_type',
    'min_duration',
    'max_duration',
    'service_radius',
    'business_type',
    'requires_license',
    'insurance_required',
    'equipment_provided',
    'materials_included'
)
ORDER BY column_name;

-- Show constraints
SELECT 
    constraint_name,
    constraint_type
FROM information_schema.table_constraints 
WHERE table_name = 'listings' 
AND constraint_name LIKE '%duration%' 
   OR constraint_name LIKE '%service%'
   OR constraint_name LIKE '%business%'
ORDER BY constraint_name;