# crm basics

## Overview

**Name:** crm requirements

**Description:** cloudless crm is simplified crm built for small business.  cloudless crm makes the important tasks of crm front and center and gets rid of all the bloat…

cloudless crm allows for
- contact database with categories
- contact capture methods
- sales outlook and pipeline
- interaction comms log of all activity - logging
- reminders persistent
- detailed notes
- attachments
- timeline visual view
- simple reports
- import contacts
- export data and contacts


**Requirements:** TECHNOLOGY
- SWIFT front end for Mac desktop
- SWIFT front end for iPad iOS version
- SQLite database
- giga file structure = just a few files AND less moving parts
- consult existing app read /desktop/cloudlessnotes
- standard vibin labs xcode structure

APP TARGETS
- the primary target is a Mac desktop application
- an iPad app will also be a target
- iOS for iphone is a target for limited functionality

MAIN FEATURES
- see customers/contacts and add customers/contacts
- maintain and see sales activity
- see activities
- customer activity see and log
- sales outlook and pipeline
- reminders
- enter customer logs and notes and attachments
- see reports


CUSTOMER CONTACT DATABASE
- cloudless crm will contain a main database of contacts
- the data collected will include; contact name, contact2, contact3, biz name, address, address 2, phone 1/2/3, email 1/2/3, industry, category of contact (see below), contact important dates and milestones
- each contaact is in one of these categories; prospect, customer, partner, vendor, industry contact, industry org, government, legal, HR
- custom fields.  a user can define custom fields for nclusion in their contact form

APP BUSINESS SETUP
- a user can set up their business basic details; name, address, people, phones, emails
- a user can set up their key products; name, description, pricing, other notes
- a user can set up their?

LANDING PAGE AND APP FLOW
- landing page is a view of upcoming actions - next action view
- landing page contains the visual schedule of all activity
- left side shows list of customers
- right side shows aactions at the top of the column
- left side traditional nav of key features; customer, actions, etc…

CAPTURING CONTACTS
- a user can manually capture contact info by filling out a contact form including their custom fields
- all fields in the contact DB are included
- a user can save a contact
- a user can see a list of contacts and edit a contact
- a user can import contact details by uploading contact details (see below)

DUPE CONTACT SEARCHING
- A user will see other contact names come up when they start entering a new contact ie auto display
- a user cannot add a dup item and the system will stop a user if the new name is within or close to an existing name in the DB.
- a user can choose to add a dupe item once it is identified ie theyc an over ride the dupe detection


ADDING INTERACTIONS AND NOTES TO CONTACT RECORDS
- a user can add details of a contact in the customer/contact record in the DB
- events are recorded manually
- the user defines the type of event or contact; casual contact, sales, related, billing related, customer service, other activity
- the date and time of the contact are recorded
- the details of the contact event are recorded

DETAILED CUSTOMER NOTES
- a user can add a detailed note to a contact record
- a user can attached a picture or image to the detailed note
- a user can see all detailed notes associated with a contact
- a user can see details ofa saved note and can edit and delete a saved detailed contact note.

CUSTOMER ATTACHMENTS
- a user can attach a file to a contact reocrd or upload a photo and save that for any contact in the DB
- a user can attach any type of file to the contact reocrd in the DB

ACTIVITY LOGGING
- a user can see all activity related to all contacts and customers.
- a user can see a log of all activity related to a contact
- the activity log shows as a listing of all activity
- each item can be expanded to see the detail of the activity
- the activity items can be searched.
- activity includes; any contact, any outbound messages, any sales activity, any changes to the contact record, any captured leads, any captured interaction

LOGGING CUSTOMER ACTIVITY - QUICK ACTION
- user will be able to log all activity related to a customer contact
- a user will be able to record basic info on the contact; time date, reason, desriotion, name of item, resolution, action steps/ticklers.
- all activity within the app is included in the log, all contacts, etc everything is recorded
- user can make a quick entry by invoking the quick action key (TBD).
- user can see a log of all customer contact activity 
- the log of activity also includes all reminders and any related sales activity


REMINDERS AND TICKLERS
- a user can set up a reminder for a contact.
- reminders are time and date based
- a user can see all reminders for each client
- and a user can see all reminders and actions for all clients
- a user can click on an item and see the details for the reminder.
- reminders can be recurring.
- the reminder generates an alert within the app telling the userof the pending activity
- the reminder can be dismissed by the end user
- the reminder or action can be marked as completed
- a user can delete a reminder/action

SALES OUTLOOK/PIPELINE
- a user can set up an individual item as a sales outlook for a contact or customer or prospect.
- there can be more than one item sales outlook per contact
- there must be a contact in the db to create a sales outlook opportunity
- the sales outlook defines: which product is being bought, start date, target end date, total value of the deal, likelihood rating (1-10)
- each outlook can have one of these status: first contact, sales process, quoted, final decision, approved/pending signatute, approved, not approved
- a user can keep a log of all activity related to the sales outlook, 
- all of this activity is also recorded in the aggregate customer log.
- a user can see all outlooks at one on screen where each outlook is represented on a tile on the main screen
- a user can see a list of all sales outlooks
- a user can see a sales outlook pipeline report showing the aggregate totals for all sales outlooks
- a user can drill down and see individual sales outlooks
- a user can archive a sales outlook for permanent storage

CUSTOMER TIMELINE VISUAL VIEW
- a user can see a calendar and can see their pending activity
- the calendar can show all contact actions or actions for a single customer
- the calendar defaults to show 1 week or 7 days and
- the calendar can be changed to a 1 month view
- a user can click on an item on the calendar and see the details for the event or pending item
- a user can mark an item as compelte and it will be crossed out on the calendar
- a user can delete an item on the visual calendar

NEXT ACTION LISTINGS AND VIEW - TODAY VIEW
- on the main landing page the user can see the next actions across all contacts/customers.
- the next action listing shows at the top of the landing page displaying the next 5 actions.
- a user can click on the 5 items and see an expanded listing of all actions pending sorted by date and contact/customer
- next actions can be marked as completed.

REPORTING SIMPLE
- a report will be created showing all pending activity for all clients or any given single client
- a report will be created showing all historical activity for a specific contact/customer.  report will aggregate data at the top and then show detailed activity at the bottom.
- a basic report will exist aggregating all contact info on a single report giving highlights of the contact DB
- a report will be created whowind the sales outlook pipeline of activity in aggregate amd the details of all sales activity

SEARCHING FOR CONTACTS
- a user will be able to perform a search throughout the crm app and find contact recrods and activity.
- search will be available on all screens throughout the app

IMPORT OF CONTACTS
- a user can import a CSV file filled with contact details
- a user will see a screen mapping data elements based on what is in the CSV file
- a user can indicate which fields map to the cloudless crm fields
- a user can see a list of all historical file imports

EXPORTING CONTACTS and activity
- a user can export all of their contacts into a csv file
- a user can share contact activity via the apple share feature

END USER CUSTOMIZATION
- user can customize contact forms
- a user can customize the contact data fields and they can add fields
- a user can change the order of the contact field entry
- a user will see a visual represetnation of the new contact form and can edit the form and dynamically see the new contact form before saving
- a user can save a new contact form configuration
- a user can revert to existing factory settings for the contact form












