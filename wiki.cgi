#!/usr/bin/env ruby
# frozen_string_literal: true

print "Content-Type: text/html; charset=UTF-8\r\n\r\n"
print <<~HTML
  <!DOCTYPE html>
  <html>
    <head>
      <meta charset="UTF-8">
      <title>Hello World</title>
    </head>
    <body>
      <h1>Hello World</h1>
    </body>
  </html>
HTML
