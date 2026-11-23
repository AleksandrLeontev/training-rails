Client.find_or_create_by!(email: "client@example.com") do |client|
  client.password = "password"
end

Manager.find_or_create_by!(email: "manager@example.com") do |manager|
  manager.password = "password"
end
