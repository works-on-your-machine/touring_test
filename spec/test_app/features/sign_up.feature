Feature: Sign up

  Scenario: User signs up with email and password
    Given I am on the sign up page
    When the agent "signs up with the email address 'test@example.com' and password 'password123'"
    Then I should be signed in
