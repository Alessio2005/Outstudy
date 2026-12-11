# Verwijdert verouderde, door Xcode beheerde profielen ("iOS Team Provisioning Profile: ...") voor de
# bundle-ID's van de app, zodat xcodebuild met -allowProvisioningUpdates een nieuw profiel maakt met de
# huidige capabilities (bijv. nadat App Groups of HealthKit in het Developer-portaal is aangezet).
# Xcode maakt deze profielen zelf opnieuw aan; handmatig gemaakte profielen worden niet aangeraakt.
# Toont ook de capabilities per bundle-ID, om fouten in het portaal snel te zien.
#
# Daarnaast: elke CI-run maakt via de API een nieuw ontwikkelcertificaat ("Created via API"). Apple staat er
# maar een paar toe, daarna faalt het archiveren. Daarom trekken we vooraf die CI-certificaten in. Alleen
# ontwikkelcertificaten met "Created via API" in de naam; distributiecertificaten en je eigen
# Xcode-certificaten worden nooit aangeraakt.
require "base64"
require "json"
require "net/http"
require "openssl"

def b64(data) = Base64.urlsafe_encode64(data, padding: false)

key = OpenSSL::PKey::EC.new(ENV.fetch("ASC_KEY_P8"))
now = Time.now.to_i
header = { alg: "ES256", kid: ENV.fetch("ASC_KEY_ID"), typ: "JWT" }
payload = { iss: ENV.fetch("ASC_ISSUER_ID"), iat: now, exp: now + 1200, aud: "appstoreconnect-v1" }
signing_input = "#{b64(header.to_json)}.#{b64(payload.to_json)}"
der = key.sign(OpenSSL::Digest.new("SHA256"), signing_input)
raw = OpenSSL::ASN1.decode(der).value.map { |v| v.value.to_s(2).rjust(32, "\0")[-32..] }.join
TOKEN = "#{signing_input}.#{b64(raw)}"

def api(method, path)
  uri = URI("https://api.appstoreconnect.apple.com#{path}")
  req = Net::HTTP.const_get(method).new(uri, "Authorization" => "Bearer #{TOKEN}")
  res = Net::HTTP.start(uri.host, uri.port, use_ssl: true) { |http| http.request(req) }
  [res.code.to_i, res.body.to_s.empty? ? {} : JSON.parse(res.body)]
end

ids = ARGV
ids.each do |identifier|
  code, body = api(:Get, "/v1/bundleIds?filter[identifier]=#{identifier}&limit=50")
  unless code == 200
    warn "Bundle-ID #{identifier} opvragen mislukt (#{code}): #{body}"
    next
  end
  bundle = body["data"].find { |b| b.dig("attributes", "identifier") == identifier }
  unless bundle
    puts "#{identifier}: nog niet geregistreerd (Xcode maakt hem aan)."
    next
  end
  _, caps = api(:Get, "/v1/bundleIds/#{bundle["id"]}/bundleIdCapabilities")
  names = (caps["data"] || []).map { |c| c.dig("attributes", "capabilityType") }
  puts "#{identifier}: capabilities #{names.sort.join(", ")}"
  _, profiles = api(:Get, "/v1/bundleIds/#{bundle["id"]}/profiles?limit=50")
  (profiles["data"] || []).each do |p|
    name = p.dig("attributes", "name").to_s
    next unless name.start_with?("iOS Team ") # alleen door Xcode beheerde profielen
    code, = api(:Delete, "/v1/profiles/#{p["id"]}")
    puts "  profiel '#{name}' (#{p.dig("attributes", "profileType")}) verwijderd: #{code}"
  end
end

# Door CI gemaakte ontwikkelcertificaten opruimen (nooit distributie).
code, certs = api(:Get, "/v1/certificates?limit=200")
if code == 200
  (certs["data"] || []).each do |c|
    type = c.dig("attributes", "certificateType").to_s
    name = c.dig("attributes", "name").to_s
    next unless %w[DEVELOPMENT IOS_DEVELOPMENT].include?(type)
    next unless name.include?("Created via API")
    code, = api(:Delete, "/v1/certificates/#{c["id"]}")
    puts "Ontwikkelcertificaat '#{name}' (#{type}) ingetrokken: #{code}"
  end
else
  warn "Certificaten opvragen mislukt (#{code}): #{certs}"
end
