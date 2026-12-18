local http = require("http")
local json = require("json")

--- Headers for api.github.com requests. Unauthenticated requests share a low
--- per-IP rate limit (shared CI runners hit it and get HTTP 403), so send a
--- token when one is available.
local function github_headers()
    local headers = {
        ["Accept"] = "application/vnd.github+json",
    }
    local token = os.getenv("GITHUB_TOKEN") or os.getenv("GH_TOKEN")
    if token and token ~= "" then
        headers["Authorization"] = "Bearer " .. token
    end
    return headers
end

--- Map of release tag -> published_at (RFC 3339) from GitHub releases.
--- Tags without a published release are simply absent (no date reported).
local function release_dates(headers)
    local dates = {}
    for page = 1, 5 do
        local resp, err = http.try_get({
            url = "https://api.github.com/repos/cisco/ChezScheme/releases?per_page=100&page=" .. page,
            headers = headers,
        })
        if err ~= nil or resp.status_code ~= 200 then
            break
        end
        local ok, releases = pcall(json.decode, resp.body)
        if not ok or type(releases) ~= "table" or #releases == 0 then
            break
        end
        for _, rel in ipairs(releases) do
            if rel.tag_name and rel.published_at and not rel.draft then
                dates[rel.tag_name] = rel.published_at
            end
        end
        if #releases < 100 then
            break
        end
    end
    return dates
end

--- Returns all available versions of Chez Scheme from GitHub tags.
--- @param ctx table Context
--- @return table Available versions
function PLUGIN:Available(ctx)
    local results = {}
    local headers = github_headers()

    -- Fetch releases from GitHub API (tags show up as releases)
    local resp, err = http.get({
        url = "https://api.github.com/repos/cisco/ChezScheme/tags?per_page=100",
        headers = headers,
    })

    if err ~= nil then
        error("Failed to fetch versions: " .. err)
    end

    if resp.status_code ~= 200 then
        error("Failed to fetch versions: HTTP " .. resp.status_code)
    end

    local dates = release_dates(headers)
    local tags = json.decode(resp.body)

    for _, tag in ipairs(tags) do
        local version = tag.name
        -- Remove 'v' prefix if present
        if version:sub(1, 1) == "v" then
            version = version:sub(2)
        end
        -- Only include version-like tags (e.g., 10.3.0, 9.5.8)
        if version:match("^%d+%.%d+") then
            table.insert(results, {
                version = version,
                note = "",
                created_at = dates[tag.name],
            })
        end
    end

    return results
end
