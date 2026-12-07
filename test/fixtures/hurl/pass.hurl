GET {{base}}/index.html
HTTP 200
[Asserts]
body contains "<title>Hurl fixture</title>"

GET {{base}}/missing
HTTP 404
