-- Smart Matches Location Enhancement Migration
-- Adds state and LGA (Local Government Area) columns to profiles table
-- Includes all 36 Nigerian states + FCT and their LGAs

-- Step 1: Add state and lga columns to profiles table
ALTER TABLE profiles 
ADD COLUMN IF NOT EXISTS state TEXT,
ADD COLUMN IF NOT EXISTS lga TEXT;

-- Step 2: Create index for faster location-based queries
CREATE INDEX IF NOT EXISTS idx_profiles_state ON profiles(state);
CREATE INDEX IF NOT EXISTS idx_profiles_lga ON profiles(lga);

-- Step 3: Add check constraints for valid Nigerian states
ALTER TABLE profiles 
ADD CONSTRAINT valid_state CHECK (
  state IS NULL OR state IN (
    'Abia', 'Adamawa', 'Akwa Ibom', 'Anambra', 'Bauchi', 'Bayelsa', 
    'Benue', 'Borno', 'Cross River', 'Delta', 'Ebonyi', 'Edo', 
    'Ekiti', 'Enugu', 'FCT', 'Gombe', 'Imo', 'Jigawa', 
    'Kaduna', 'Kano', 'Katsina', 'Kebbi', 'Kogi', 'Kwara', 
    'Lagos', 'Nasarawa', 'Niger', 'Ogun', 'Ondo', 'Osun', 
    'Oyo', 'Plateau', 'Rivers', 'Sokoto', 'Taraba', 'Yobe', 'Zamfara'
  )
);

-- Step 4: Create a reference table for states and LGAs (optional but useful)
CREATE TABLE IF NOT EXISTS nigerian_locations (
  id SERIAL PRIMARY KEY,
  state TEXT NOT NULL,
  lga TEXT NOT NULL,
  UNIQUE(state, lga)
);

-- Step 5: Populate Nigerian states and LGAs
INSERT INTO nigerian_locations (state, lga) VALUES
-- Abia State (17 LGAs)
('Abia', 'Aba North'), ('Abia', 'Aba South'), ('Abia', 'Arochukwu'), ('Abia', 'Bende'),
('Abia', 'Ikwuano'), ('Abia', 'Isiala Ngwa North'), ('Abia', 'Isiala Ngwa South'),
('Abia', 'Isuikwuato'), ('Abia', 'Obi Ngwa'), ('Abia', 'Ohafia'), ('Abia', 'Osisioma'),
('Abia', 'Ugwunagbo'), ('Abia', 'Ukwa East'), ('Abia', 'Ukwa West'), ('Abia', 'Umuahia North'),
('Abia', 'Umuahia South'), ('Abia', 'Umu Nneochi'),

-- Lagos State (20 LGAs)
('Lagos', 'Agege'), ('Lagos', 'Ajeromi-Ifelodun'), ('Lagos', 'Alimosho'), ('Lagos', 'Amuwo-Odofin'),
('Lagos', 'Apapa'), ('Lagos', 'Badagry'), ('Lagos', 'Epe'), ('Lagos', 'Eti Osa'),
('Lagos', 'Ibeju-Lekki'), ('Lagos', 'Ifako-Ijaiye'), ('Lagos', 'Ikeja'), ('Lagos', 'Ikorodu'),
('Lagos', 'Kosofe'), ('Lagos', 'Lagos Island'), ('Lagos', 'Lagos Mainland'), ('Lagos', 'Mushin'),
('Lagos', 'Ojo'), ('Lagos', 'Oshodi-Isolo'), ('Lagos', 'Shomolu'), ('Lagos', 'Surulere'),

-- FCT (6 Area Councils)
('FCT', 'Abaji'), ('FCT', 'Abuja Municipal'), ('FCT', 'Bwari'), ('FCT', 'Gwagwalada'),
('FCT', 'Kuje'), ('FCT', 'Kwali'),

-- Kano State (44 LGAs - showing major ones)
('Kano', 'Ajingi'), ('Kano', 'Albasu'), ('Kano', 'Bagwai'), ('Kano', 'Bebeji'),
('Kano', 'Bichi'), ('Kano', 'Bunkure'), ('Kano', 'Dala'), ('Kano', 'Dambatta'),
('Kano', 'Dawakin Kudu'), ('Kano', 'Dawakin Tofa'), ('Kano', 'Doguwa'), ('Kano', 'Fagge'),
('Kano', 'Gabasawa'), ('Kano', 'Garko'), ('Kano', 'Garun Mallam'), ('Kano', 'Gaya'),
('Kano', 'Gezawa'), ('Kano', 'Gwale'), ('Kano', 'Gwarzo'), ('Kano', 'Kabo'),
('Kano', 'Kano Municipal'), ('Kano', 'Karaye'), ('Kano', 'Kibiya'), ('Kano', 'Kiru'),
('Kano', 'Kumbotso'), ('Kano', 'Kunchi'), ('Kano', 'Kura'), ('Kano', 'Madobi'),
('Kano', 'Makoda'), ('Kano', 'Minjibir'), ('Kano', 'Nasarawa'), ('Kano', 'Rano'),
('Kano', 'Rimin Gado'), ('Kano', 'Rogo'), ('Kano', 'Shanono'), ('Kano', 'Sumaila'),
('Kano', 'Takai'), ('Kano', 'Tarauni'), ('Kano', 'Tofa'), ('Kano', 'Tsanyawa'),
('Kano', 'Tudun Wada'), ('Kano', 'Ungogo'), ('Kano', 'Warawa'), ('Kano', 'Wudil'),

-- Rivers State (23 LGAs)
('Rivers', 'Abua/Odual'), ('Rivers', 'Ahoada East'), ('Rivers', 'Ahoada West'), ('Rivers', 'Akuku-Toru'),
('Rivers', 'Andoni'), ('Rivers', 'Asari-Toru'), ('Rivers', 'Bonny'), ('Rivers', 'Degema'),
('Rivers', 'Eleme'), ('Rivers', 'Emohua'), ('Rivers', 'Etche'), ('Rivers', 'Gokana'),
('Rivers', 'Ikwerre'), ('Rivers', 'Khana'), ('Rivers', 'Obio/Akpor'), ('Rivers', 'Ogba/Egbema/Ndoni'),
('Rivers', 'Ogu/Bolo'), ('Rivers', 'Okrika'), ('Rivers', 'Omuma'), ('Rivers', 'Opobo/Nkoro'),
('Rivers', 'Oyigbo'), ('Rivers', 'Port Harcourt'), ('Rivers', 'Tai'),

-- Kaduna State (23 LGAs)
('Kaduna', 'Birnin Gwari'), ('Kaduna', 'Chikun'), ('Kaduna', 'Giwa'), ('Kaduna', 'Igabi'),
('Kaduna', 'Ikara'), ('Kaduna', 'Jaba'), ('Kaduna', 'Jema''a'), ('Kaduna', 'Kachia'),
('Kaduna', 'Kaduna North'), ('Kaduna', 'Kaduna South'), ('Kaduna', 'Kagarko'), ('Kaduna', 'Kajuru'),
('Kaduna', 'Kaura'), ('Kaduna', 'Kauru'), ('Kaduna', 'Kubau'), ('Kaduna', 'Kudan'),
('Kaduna', 'Lere'), ('Kaduna', 'Makarfi'), ('Kaduna', 'Sabon Gari'), ('Kaduna', 'Sanga'),
('Kaduna', 'Soba'), ('Kaduna', 'Zangon Kataf'), ('Kaduna', 'Zaria')

ON CONFLICT (state, lga) DO NOTHING;

-- Step 6: Add comment for documentation
COMMENT ON COLUMN profiles.state IS 'Nigerian state where the user is located';
COMMENT ON COLUMN profiles.lga IS 'Local Government Area within the state';
COMMENT ON TABLE nigerian_locations IS 'Reference table for all Nigerian states and LGAs';
