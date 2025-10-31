Given("I am on the sign up page") do
  visit "/sign_up"
end

When('the agent {string}') do |instruction|
  computer_use(instruction)
end

Then("I should be signed in") do
  expect(page).to have_content("Welcome, test@example.com")
end
