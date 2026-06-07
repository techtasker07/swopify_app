import { serve } from "https://deno.land/std@0.168.0/http/server.ts"
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2'

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
}

const normalizeText = (value: unknown) =>
  String(value ?? '')
    .trim()
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, ' ')
    .replace(/\s+/g, ' ')

const normalizePhone = (value: unknown) => {
  const digits = String(value ?? '').replace(/\D/g, '')
  if (digits.startsWith('234') && digits.length >= 13) return digits.slice(-10)
  if (digits.startsWith('0') && digits.length === 11) return digits.slice(1)
  return digits.slice(-10)
}

const namesMatch = (entity: any, data: any) => {
  const expectedFirstName = normalizeText(data.expected_first_name)
  const expectedLastName = normalizeText(data.expected_last_name)
  const returnedFirstName = normalizeText(
    entity.firstname ?? entity.first_name ?? entity.firstName,
  )
  const returnedLastName = normalizeText(
    entity.lastname ?? entity.last_name ?? entity.lastName ?? entity.surname,
  )
  const returnedFullName = normalizeText(
    entity.name ??
      entity.full_name ??
      [entity.firstname, entity.middlename, entity.lastname].filter(Boolean).join(' '),
  )

  if (!expectedFirstName || !expectedLastName) return false
  if (returnedFirstName && returnedLastName) {
    return returnedFirstName === expectedFirstName && returnedLastName === expectedLastName
  }

  return (
    returnedFullName.includes(expectedFirstName) &&
    returnedFullName.includes(expectedLastName)
  )
}

const phoneMatches = (entity: any, data: any) => {
  const expectedPhone = normalizePhone(data.expected_phone_number)
  const returnedPhone = normalizePhone(
    entity.phone ?? entity.phone_number ?? entity.mobile ?? entity.telephone,
  )

  if (!expectedPhone) return false
  return returnedPhone === expectedPhone
}

const businessNameMatches = (entity: any, data: any) => {
  const expectedBusinessName = normalizeText(data.expected_business_name)
  const returnedBusinessName = normalizeText(
    entity.name ??
      entity.company_name ??
      entity.business_name ??
      entity.companyName ??
      entity.rc_company_name,
  )

  if (!expectedBusinessName || !returnedBusinessName) return false
  return (
    returnedBusinessName === expectedBusinessName ||
    returnedBusinessName.includes(expectedBusinessName) ||
    expectedBusinessName.includes(returnedBusinessName)
  )
}

serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders })
  }

  try {
    const { type, data, userId } = await req.json()
    
    const DOJAH_APP_ID = '6a0f196f6e604efdf50b403b'
    const DOJAH_API_KEY = 'tUjlQBsX3RMiC7va'
    const DOJAH_PUBLIC_KEY = 'prod_pk_2ilhG00rHz1dYbbHEontaXSMi'

    const supabaseClient = createClient(
      Deno.env.get('SUPABASE_URL') ?? '',
      Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? ''
    )

    let dojahResponse
    let verificationData: any = {}

    // Handle different verification types
    switch (type) {
      case 'bvn':
        dojahResponse = await fetch('https://api.dojah.io/api/v1/kyc/bvn', {
          method: 'POST',
          headers: {
            'Authorization': DOJAH_API_KEY,
            'AppId': DOJAH_APP_ID,
            'Content-Type': 'application/json',
          },
          body: JSON.stringify({
            bvn: data.bvn,
          }),
        })
        break

      case 'nin':
        dojahResponse = await fetch('https://api.dojah.io/api/v1/kyc/nin', {
          method: 'POST',
          headers: {
            'Authorization': DOJAH_API_KEY,
            'AppId': DOJAH_APP_ID,
            'Content-Type': 'application/json',
          },
          body: JSON.stringify({
            nin: data.nin,
          }),
        })
        break

      case 'drivers_license':
        dojahResponse = await fetch('https://api.dojah.io/api/v1/kyc/dl', {
          method: 'POST',
          headers: {
            'Authorization': DOJAH_API_KEY,
            'AppId': DOJAH_APP_ID,
            'Content-Type': 'application/json',
          },
          body: JSON.stringify({
            license_number: data.license_number,
          }),
        })
        break

      case 'phone':
        dojahResponse = await fetch('https://api.dojah.io/api/v1/kyc/phone_number', {
          method: 'POST',
          headers: {
            'Authorization': DOJAH_API_KEY,
            'AppId': DOJAH_APP_ID,
            'Content-Type': 'application/json',
          },
          body: JSON.stringify({
            phone_number: data.phone_number,
          }),
        })
        break

      case 'business':
        dojahResponse = await fetch('https://api.dojah.io/api/v1/kyb/cac', {
          method: 'POST',
          headers: {
            'Authorization': DOJAH_API_KEY,
            'AppId': DOJAH_APP_ID,
            'Content-Type': 'application/json',
          },
          body: JSON.stringify({
            rc_number: data.rc_number,
          }),
        })
        break

      default:
        throw new Error('Invalid verification type')
    }

    const result = await dojahResponse.json()

    if (result.error || !result.entity) {
      throw new Error(result.message || 'Verification failed')
    }

    // Extract relevant data based on type
    const entity = result.entity
    const matchChecks: any = {}

    if (type === 'bvn' || type === 'nin') {
      matchChecks.name_match = namesMatch(entity, data)
      matchChecks.phone_match = phoneMatches(entity, data)
    }

    if (type === 'business') {
      matchChecks.business_name_match = businessNameMatches(entity, data)
    }

    const detailsMatched = Object.values(matchChecks).every(Boolean)

    verificationData = {
      verified: detailsMatched,
      details_matched: detailsMatched,
      full_name: entity.firstname && entity.lastname 
        ? `${entity.firstname} ${entity.lastname}` 
        : entity.name || null,
      date_of_birth: entity.birthdate || null,
      phone_number: entity.phone || data.phone_number || null,
      address: entity.address || null,
      expected_details: {
        first_name: data.expected_first_name || null,
        last_name: data.expected_last_name || null,
        phone_number: data.expected_phone_number || null,
        business_name: data.expected_business_name || null,
      },
      match_checks: matchChecks,
      verification_response: result,
    }

    if (!detailsMatched) {
      const mismatchMessage =
        type === 'business'
          ? 'Verification returned a business record, but the registered business name did not match the details you provided.'
          : 'Verification returned an identity record, but the returned name or phone number did not match the details you provided.'

      await supabaseClient
        .from('verification_requests')
        .update({
          status: 'failed',
          error_message: mismatchMessage,
          verification_data: verificationData,
        })
        .eq('user_id', userId)
        .eq('verification_type', type)
        .eq('status', 'pending')

      return new Response(
        JSON.stringify({
          success: false,
          error: mismatchMessage,
          data: verificationData,
        }),
        {
          headers: { ...corsHeaders, 'Content-Type': 'application/json' },
          status: 200,
        },
      )
    }

    // Update verification_requests table
    const { error: updateError } = await supabaseClient
      .from('verification_requests')
      .update({
        status: 'verified',
        verified_at: new Date().toISOString(),
        verification_data: verificationData,
      })
      .eq('user_id', userId)
      .eq('verification_type', type)
      .eq('status', 'pending')

    if (updateError) throw updateError

    // Update profiles table verification status
    const updateFields: any = {
      verification_status: 'verified',
      verified_at: new Date().toISOString(),
    }

    if (type === 'bvn') {
      updateFields.bvn_verified = true
      updateFields.nin_verified = true
    }
    if (type === 'nin') updateFields.nin_verified = true
    if (type === 'phone') updateFields.phone_verified = true
    if (type === 'business') updateFields.business_verified = true

    const { error: profileError } = await supabaseClient
      .from('profiles')
      .update(updateFields)
      .eq('id', userId)

    if (profileError) throw profileError

    return new Response(
      JSON.stringify({ 
        success: true, 
        data: verificationData,
        message: 'Verification successful'
      }),
      { 
        headers: { ...corsHeaders, 'Content-Type': 'application/json' },
        status: 200 
      }
    )

  } catch (error) {
    console.error('Verification error:', error)
    return new Response(
      JSON.stringify({ 
        success: false, 
        error: error.message 
      }),
      { 
        headers: { ...corsHeaders, 'Content-Type': 'application/json' },
        status: 400 
      }
    )
  }
})
