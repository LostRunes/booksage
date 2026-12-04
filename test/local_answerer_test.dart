import 'package:booksage/data/local_answerer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final passages = [
    {
      'content':
          'The First Amendment protects the right to freedom of religious conscience and practice. '
          '[Figure: A protest sign.] Defamation is not protected by the First Amendment. '
          'Courts have long debated the limits of free speech in schools.',
    },
    {'content': 'Federalism divides power between the national government and the states. It began in 1787.'},
  ];
  final glossary = [(term: 'federalism', definition: 'two levels of government sharing power', topic: 'Federalism')];

  test('picks the sentence that matches the question phrase, without figure captions', () {
    final a = LocalAnswerer.answer(
      question: 'What does the First Amendment protect?',
      passages: passages,
      glossary: glossary,
    );
    expect(a.text, startsWith('The First Amendment protects'));
    expect(a.text, isNot(contains('[Figure')));
  });

  test('key term definition comes first', () {
    final a = LocalAnswerer.answer(question: 'What is federalism?', passages: passages, glossary: glossary);
    expect(a.text, startsWith('**federalism**: two levels'));
  });

  test('follow-ups reuse the previous question', () {
    final a = LocalAnswerer.answer(
      question: 'when did it start?',
      passages: passages,
      glossary: glossary,
      previousQuestion: 'What is federalism?',
    );
    expect(a.text, contains('Federalism divides power'));
  });

  test('off-topic questions are not answered', () {
    final a = LocalAnswerer.answer(
      question: 'Who won the 2022 World Cup final?',
      passages: passages,
      glossary: glossary,
    );
    expect(a.text, isNull);
  });

  test('stemming matches plural and past forms', () {
    expect(LocalAnswerer.stem('membranes'), LocalAnswerer.stem('membrane'));
    expect(LocalAnswerer.stem('taxed'), 'tax');
    expect(LocalAnswerer.stem('colonies'), 'colony');
  });
}
