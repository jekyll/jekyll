Feature: Sibling layout formats
  As a site author
  I want a page or post to have HTML and calendar representations
  Without changing its primary URL

  Background:
    Given I have a _layouts directory
    And I have a "_layouts/event.html" file with content:
      """
      ---
      ---
      HTML:{{ content }}
      """
    And I have a "_layouts/event.ical" file with content:
      """
      ---
      ---
      ICAL:{{ content }}
      """

  Scenario: A page has separate layout outputs
    Given I have an "event.html" page with layout "event" that contains "Meeting"
    When I run jekyll build
    Then I should get a zero exit status
    And I should see "HTML:Meeting" in "_site/event.html"
    And I should see "ICAL:Meeting" in "_site/event.ical"

  Scenario: A post has separate layout outputs
    Given I have a _posts directory
    And I have the following post:
      | title   | date       | layout | content |
      | Meeting | 2020-01-02 | event  | Body    |
    When I run jekyll build
    Then I should get a zero exit status
    And I should see "HTML:<p>Body</p>" in "_site/2020/01/02/meeting.html"
    And I should see "ICAL:<p>Body</p>" in "_site/2020/01/02/meeting.ical"

  Scenario: Pretty URLs keep index filenames for alternate formats
    Given I have an "event.md" file with content:
      """
      ---
      layout: event
      permalink: /meeting/
      ---
      Body
      """
    When I run jekyll build
    Then I should get a zero exit status
    And I should see "HTML:<p>Body</p>" in "_site/meeting/index.html"
    And I should see "ICAL:<p>Body</p>" in "_site/meeting/index.ical"
