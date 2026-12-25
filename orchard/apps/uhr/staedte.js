.pragma library
// Städte für die Weltzeit: [Name deutsch, Name englisch, Zeitzone, Breite, Länge]
var liste = [
    ["Berlin", "Berlin", "Europe/Berlin", 52.52, 13.40],
    ["Wien", "Vienna", "Europe/Vienna", 48.21, 16.37],
    ["Zürich", "Zurich", "Europe/Zurich", 47.37, 8.54],
    ["London", "London", "Europe/London", 51.51, -0.13],
    ["Paris", "Paris", "Europe/Paris", 48.86, 2.35],
    ["Madrid", "Madrid", "Europe/Madrid", 40.42, -3.70],
    ["Lissabon", "Lisbon", "Europe/Lisbon", 38.72, -9.14],
    ["Rom", "Rome", "Europe/Rome", 41.90, 12.50],
    ["Amsterdam", "Amsterdam", "Europe/Amsterdam", 52.37, 4.90],
    ["Stockholm", "Stockholm", "Europe/Stockholm", 59.33, 18.07],
    ["Oslo", "Oslo", "Europe/Oslo", 59.91, 10.75],
    ["Helsinki", "Helsinki", "Europe/Helsinki", 60.17, 24.94],
    ["Warschau", "Warsaw", "Europe/Warsaw", 52.23, 21.01],
    ["Prag", "Prague", "Europe/Prague", 50.08, 14.44],
    ["Athen", "Athens", "Europe/Athens", 37.98, 23.73],
    ["Istanbul", "Istanbul", "Europe/Istanbul", 41.01, 28.98],
    ["Kiew", "Kyiv", "Europe/Kyiv", 50.45, 30.52],
    ["Moskau", "Moscow", "Europe/Moscow", 55.76, 37.62],
    ["Reykjavík", "Reykjavik", "Atlantic/Reykjavik", 64.15, -21.94],
    ["Kairo", "Cairo", "Africa/Cairo", 30.04, 31.24],
    ["Lagos", "Lagos", "Africa/Lagos", 6.52, 3.38],
    ["Nairobi", "Nairobi", "Africa/Nairobi", -1.29, 36.82],
    ["Johannesburg", "Johannesburg", "Africa/Johannesburg", -26.20, 28.05],
    ["Casablanca", "Casablanca", "Africa/Casablanca", 33.57, -7.59],
    ["Dubai", "Dubai", "Asia/Dubai", 25.20, 55.27],
    ["Teheran", "Tehran", "Asia/Tehran", 35.69, 51.39],
    ["Karatschi", "Karachi", "Asia/Karachi", 24.86, 67.01],
    ["Delhi", "Delhi", "Asia/Kolkata", 28.61, 77.21],
    ["Mumbai", "Mumbai", "Asia/Kolkata", 19.08, 72.88],
    ["Kathmandu", "Kathmandu", "Asia/Kathmandu", 27.72, 85.32],
    ["Dhaka", "Dhaka", "Asia/Dhaka", 23.81, 90.41],
    ["Bangkok", "Bangkok", "Asia/Bangkok", 13.76, 100.50],
    ["Jakarta", "Jakarta", "Asia/Jakarta", -6.21, 106.85],
    ["Singapur", "Singapore", "Asia/Singapore", 1.35, 103.82],
    ["Hongkong", "Hong Kong", "Asia/Hong_Kong", 22.32, 114.17],
    ["Peking", "Beijing", "Asia/Shanghai", 39.90, 116.41],
    ["Shanghai", "Shanghai", "Asia/Shanghai", 31.23, 121.47],
    ["Taipeh", "Taipei", "Asia/Taipei", 25.03, 121.57],
    ["Seoul", "Seoul", "Asia/Seoul", 37.57, 126.98],
    ["Tokio", "Tokyo", "Asia/Tokyo", 35.68, 139.69],
    ["Manila", "Manila", "Asia/Manila", 14.60, 120.98],
    ["Perth", "Perth", "Australia/Perth", -31.95, 115.86],
    ["Adelaide", "Adelaide", "Australia/Adelaide", -34.93, 138.60],
    ["Sydney", "Sydney", "Australia/Sydney", -33.87, 151.21],
    ["Melbourne", "Melbourne", "Australia/Melbourne", -37.81, 144.96],
    ["Brisbane", "Brisbane", "Australia/Brisbane", -27.47, 153.03],
    ["Auckland", "Auckland", "Pacific/Auckland", -36.85, 174.76],
    ["Honolulu", "Honolulu", "Pacific/Honolulu", 21.31, -157.86],
    ["Anchorage", "Anchorage", "America/Anchorage", 61.22, -149.90],
    ["Vancouver", "Vancouver", "America/Vancouver", 49.28, -123.12],
    ["Los Angeles", "Los Angeles", "America/Los_Angeles", 34.05, -118.24],
    ["San Francisco", "San Francisco", "America/Los_Angeles", 37.77, -122.42],
    ["Denver", "Denver", "America/Denver", 39.74, -104.99],
    ["Phoenix", "Phoenix", "America/Phoenix", 33.45, -112.07],
    ["Chicago", "Chicago", "America/Chicago", 41.88, -87.63],
    ["Mexiko-Stadt", "Mexico City", "America/Mexico_City", 19.43, -99.13],
    ["Toronto", "Toronto", "America/Toronto", 43.65, -79.38],
    ["New York", "New York", "America/New_York", 40.71, -74.01],
    ["Havanna", "Havana", "America/Havana", 23.11, -82.37],
    ["Bogotá", "Bogota", "America/Bogota", 4.71, -74.07],
    ["Lima", "Lima", "America/Lima", -12.05, -77.04],
    ["Santiago", "Santiago", "America/Santiago", -33.45, -70.67],
    ["Buenos Aires", "Buenos Aires", "America/Argentina/Buenos_Aires", -34.60, -58.38],
    ["São Paulo", "São Paulo", "America/Sao_Paulo", -23.55, -46.63],
    ["Rio de Janeiro", "Rio de Janeiro", "America/Sao_Paulo", -22.91, -43.17],
    ["Nuuk", "Nuuk", "America/Nuuk", 64.18, -51.72]
];

// Ort zu einer Zeitzone (erste passende Stadt) oder null
function zuZone(z) {
    for (var i = 0; i < liste.length; i++)
        if (liste[i][2] === z)
            return liste[i];
    return null;
}
// Eintrag „Zone“ oder „Zone#Stadt“: Stadtname, sonst die Zone ohne Region
function zone(eintrag) {
    return eintrag.split("#")[0];
}
function stadt(eintrag) {
    var n = eintrag.split("#")[1] || "";
    for (var i = 0; i < liste.length; i++)
        if (liste[i][2] === zone(eintrag) && (n === "" || liste[i][0] === n || liste[i][1] === n))
            return liste[i];
    return null;
}
function name(eintrag, deutsch) {
    var s = stadt(eintrag);
    if (s)
        return deutsch ? s[0] : s[1];
    if (eintrag.indexOf("#") > 0)
        return eintrag.split("#")[1];
    var t = zone(eintrag).split("/");
    return t[t.length - 1].replace(/_/g, " ");
}
