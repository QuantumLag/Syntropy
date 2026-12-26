/**
 * Builds the Syntropy feedback forms in your Google account.
 *
 * 1. Open https://script.google.com and create a new project.
 * 2. Replace everything in the editor with this file, then save.
 * 3. Choose a function at the top and press Run:
 *      createRealForm  - empty form to share with real people
 *      createTestForm  - copy titled "Test data", filled with made-up replies
 * 4. Links to the form appear in the execution log.
 *
 * Each run creates a new form, so run each function once.
 */

const TITLE = 'Syntropy prototype feedback';

function createRealForm() {
  const form = buildForm_(TITLE,
    'Syntropy helps relief teams map incidents and send the right volunteers. ' +
    'Please try the prototype first, then tell us what you honestly think. ' +
    'It takes about 2 minutes. Leaving your email is optional.').form;
  form.addTextItem().setTitle('Your email (optional)')
    .setHelpText('Only used if we have a question about your feedback.')
    .setValidation(FormApp.createTextValidation()
      .setHelpText('Please enter a valid email address.')
      .requireTextIsEmail().build());
  Logger.log('Share this link: ' + form.getPublishedUrl());
  Logger.log('Edit and see responses: ' + form.getEditUrl());
}

function createTestForm() {
  const built = buildForm_(TITLE + ' - Test data',
    'Test copy with made-up replies, for previewing the charts. Not real feedback.');
  testReplies_().forEach(function (answers) {
    const response = built.form.createResponse();
    built.items.forEach(function (item, i) {
      if (answers[i] !== '') response.withItemResponse(item.createResponse(answers[i]));
    });
    response.submit();
  });
  built.form.setAcceptingResponses(false); // keeps real answers out of this copy
  Logger.log('Open the Responses tab here: ' + built.form.getEditUrl());
}

function buildForm_(title, description) {
  const form = FormApp.create(title);
  form.setDescription(description);
  form.setCollectEmail(false);
  const scale = function (question, low, high, from, to) {
    return form.addScaleItem().setTitle(question)
      .setBounds(from, to).setLabels(low, high).setRequired(true);
  };
  const items = [
    form.addMultipleChoiceItem().setTitle('Which best describes you?')
      .setChoiceValues(['Student', 'NGO worker', 'Volunteer', 'Other']).setRequired(true),
    form.addCheckboxItem().setTitle('Which parts did you try?')
      .setChoiceValues(['Dashboard', 'Map', 'Uploads', 'Volunteer app', 'Offline reporting'])
      .setRequired(true),
    scale('How easy was it to use?', 'Very hard', 'Very easy', 1, 5),
    scale('How clear was the map and incident information?', 'Very unclear', 'Very clear', 1, 5),
    scale('How useful were the suggested volunteers for each incident?', 'Not useful', 'Very useful', 1, 5),
    scale('How useful would offline reporting be in remote areas?', 'Not useful', 'Very useful', 1, 5),
    form.addMultipleChoiceItem().setTitle('Would you use this in a real emergency?')
      .setChoiceValues(['Yes', 'Maybe', 'No']).setRequired(true),
    form.addParagraphTextItem().setTitle('What did you like most?'),
    form.addParagraphTextItem().setTitle('What was confusing or missing?'),
    scale('How likely are you to recommend it?', 'Not at all likely', 'Extremely likely', 0, 10),
  ];
  // Newer Google accounts create forms unpublished, which would block replies.
  if (typeof form.setPublished === 'function') form.setPublished(true);
  return { form: form, items: items };
}

/** Made-up answers, one row per reply, in the same order as the questions. */
function testReplies_() {
  const D = 'Dashboard', M = 'Map', U = 'Uploads', V = 'Volunteer app', O = 'Offline reporting';
  return [
    ['NGO worker', [D, M], 5, 5, 4, 5, 'Yes', 'Seeing every incident on one map.', '', 9],
    ['NGO worker', [D, M, U], 4, 4, 4, 5, 'Yes', 'Uploading a report and having it read automatically.', 'Not sure which file types work.', 8],
    ['NGO worker', [D, M, V], 4, 5, 5, 5, 'Yes', 'Volunteers suggested by skill and distance.', 'Needs a local language option.', 9],
    ['Volunteer', [V, O], 5, 4, 4, 5, 'Yes', 'Reports are kept until the phone has signal.', '', 10],
    ['NGO worker', [D], 3, 4, 3, 4, 'Maybe', 'Quick overview of open incidents.', 'Too much on the first screen.', 6],
    ['Volunteer', [V], 4, 3, 4, 5, 'Yes', 'My mission is easy to find.', 'Installing the app took a few tries.', 8],
    ['Other', [D, M], 4, 4, 3, 4, 'Maybe', 'The map.', 'I did not know why a volunteer was suggested.', 7],
    ['NGO worker', [D, U], 3, 4, 4, 5, 'Maybe', 'Less typing from paper reports.', 'We would need several coordinator logins.', 7],
    ['Student', [M, V, O], 5, 5, 5, 5, 'Yes', 'Offline mode.', '', 10],
    ['NGO worker', [D, M, V], 4, 5, 4, 4, 'Yes', 'It says when a location is not confirmed.', '', 8],
    ['Volunteer', [V, O], 3, 3, 3, 5, 'Maybe', 'Sending a report without internet.', 'Unclear if my report was sent.', 6],
    ['Other', [D], 2, 3, 3, 3, 'No', 'The idea is good.', 'I needed someone to explain it.', 4],
    ['NGO worker', [D, M, U, V], 5, 5, 4, 5, 'Yes', 'Everything is in one place.', 'Would like to export reports.', 9],
    ['NGO worker', [U, M], 4, 4, 5, 4, 'Yes', 'Urgent incidents stand out.', '', 9],
    ['Student', [D, V], 4, 4, 4, 4, 'Maybe', 'Looks like a real app.', 'Text is small on my phone.', 7],
  ];
}
