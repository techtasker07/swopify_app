-- =============================================
-- Fix Duration Hours Column Migration
-- Ensures duration_hours column exists in listings table
-- =============================================

-- Add duration_hours column if it doesn't exist
ALTER TABLE listings ADD COLUMN IF NOT EXISTS duration_hours DECIMAL(6,2);

-- Add constraint for duration_hours if it doesn't exist
DO $$ 
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.table_constraints 
        WHERE constraint_name = 'valid_duration_hours' 
        AND table_name = 'listings'
    ) THEN
        ALTER TABLE listings ADD CONSTRAINT valid_duration_hours 
        CHECK (duration_hours IS NULL OR duration_hours > 0);
    END IF;
END $$;

-- Add time_period column if it doesn't exist (related field)
ALTER TABLE listings ADD COLUMN IF NOT EXISTS time_period VARCHAR(20);

-- Add constraint for time_period if it doesn't exist
DO $$ 
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.table_constraints 
        WHERE constraint_name = 'valid_time_period' 
        AND table_name = 'listings'
    ) THEN
        ALTER TABLE listings ADD CONSTRAINT valid_time_period 
        CHECK (time_period IS NULL OR time_period IN ('hourly', 'daily', 'weekly', 'monthly', 'project', 'custom'));
    END IF;
END $$;

-- Add availability_schedule column if it doesn't exist
ALTER TABLE listings ADD COLUMN IF NOT EXISTS availability_schedule JSONB;

-- Add comment for documentation
COMMENT ON COLUMN listings.duration_hours IS 'Duration in hours for service listings';
COMMENT ON COLUMN listings.time_period IS 'Time period type for service pricing';
COMMENT ON COLUMN listings.availability_schedule IS 'Complex schedule data for service availability';

-- Verify the columns exist
SELECT column_name, data_type, is_nullable 
FROM information_schema.columns 
WHERE table_name = 'listings' 
AND column_name IN ('duration_hours', 'time_period', 'availability_schedule')
ORDER BY column_name;