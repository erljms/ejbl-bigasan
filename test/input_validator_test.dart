import 'package:flutter_test/flutter_test.dart';
import 'package:ejbl_bigasan/core/utils/input_validator.dart';

void main() {
  group('InputValidator.containsFoulWords', () {
    test('blocks English and Filipino profanity including obfuscated forms', () {
      expect(InputValidator.containsFoulWords('fuck this order'), isTrue);
      expect(InputValidator.containsFoulWords('f4ck off'), isTrue);
      expect(InputValidator.containsFoulWords('sh1t quality'), isTrue);
      expect(InputValidator.containsFoulWords('putangina mo'), isTrue);
      expect(InputValidator.containsFoulWords('putang ina'), isTrue);
      expect(InputValidator.containsFoulWords('gago ka'), isTrue);
      expect(InputValidator.containsFoulWords('tarantado'), isTrue);
      expect(InputValidator.containsFoulWords('buwisit na delivery'), isTrue);
      expect(InputValidator.containsFoulWords('puuuuta'), isTrue);
    });

    test('allows legitimate Philippine rice-store and accounting terms', () {
      expect(InputValidator.containsFoulWords('Sinandomeng Special 25kg'), isFalse);
      expect(InputValidator.containsFoulWords('Premium Hasmin'), isFalse);
      expect(InputValidator.containsFoulWords('Dinorado Rice'), isFalse);
      expect(InputValidator.containsFoulWords('Central Luzon Grains Trading'), isFalse);
      expect(InputValidator.containsFoulWords('GA-RA-HE Carinderia'), isFalse);
      expect(InputValidator.containsFoulWords('Caribbean Grill'), isFalse);
      expect(InputValidator.containsFoulWords('Blk 9 Lot 1, Phase 5E, Verdantpoint, San Isidro, Rodriguez, Rizal'), isFalse);
      expect(InputValidator.containsFoulWords('Assistant cashier class assessment'), isFalse);
      expect(InputValidator.containsFoulWords('Puhunan restock and sobra cash'), isFalse);
    });
  });

  group('InputValidator.isGibberish', () {
    test('blocks keyboard mashes, repeated chars, symbol spam, and consonant nonsense', () {
      expect(InputValidator.isGibberish('myjyrfg'), isTrue);
      expect(InputValidator.isGibberish('aaa'), isTrue);
      expect(InputValidator.isGibberish('fuuuuel'), isTrue);
      expect(InputValidator.isGibberish('ajfkg'), isTrue);
      expect(InputValidator.isGibberish('efgjka'), isTrue);
      expect(InputValidator.isGibberish('dsadasas'), isTrue);
      expect(InputValidator.isGibberish('asdasd'), isTrue);
      expect(InputValidator.isGibberish('sadasd'), isTrue);
      expect(InputValidator.isGibberish('awdawd'), isTrue);
      expect(InputValidator.isGibberish('qweqwe'), isTrue);
      expect(InputValidator.isGibberish('laksjd'), isTrue);
      expect(InputValidator.isGibberish('askdjh'), isTrue);
      expect(InputValidator.isGibberish('fadsfa'), isTrue);
      expect(InputValidator.isGibberish('asd'), isTrue);
      expect(InputValidator.isGibberish('qwe'), isTrue);
      expect(InputValidator.isGibberish('zxc'), isTrue);
      expect(InputValidator.isGibberish('asdfghjkl'), isTrue);
      expect(InputValidator.isGibberish('qwertyuiop'), isTrue);
      expect(InputValidator.isGibberish('zxcvbnm'), isTrue);
      expect(InputValidator.isGibberish('aaaaaaaaaa'), isTrue);
      expect(InputValidator.isGibberish('@@@###!!!'), isTrue);
      expect(InputValidator.isGibberish('123456789'), isTrue);
      expect(InputValidator.isGibberish('bcdfghjklm'), isTrue);
      expect(InputValidator.isGibberish('ababababab'), isTrue);
    });

    test('allows legitimate descriptions, addresses, and business abbreviations', () {
      expect(InputValidator.isGibberish('Customer cancelled order before dispatch'), isFalse);
      expect(InputValidator.isGibberish('Electricity bill Meralco'), isFalse);
      expect(InputValidator.isGibberish('GCash InstaPay payment'), isFalse);
      expect(InputValidator.isGibberish('BPI bank transfer'), isFalse);
      expect(InputValidator.isGibberish('Additional store expansion capital'), isFalse);
      expect(InputValidator.isGibberish('Blk 9 Lot 1 Phase 5E Brgy San Isidro'), isFalse);
    });
  });

  group('InputValidator field validators', () {
    test('validateCode accepts valid rice/invoice codes and blocks bad input', () {
      expect(InputValidator.validateCode('CP', fieldName: 'Rice code'), isNull);
      expect(InputValidator.validateCode('SI-0001', fieldName: 'Reference'), isNull);
      expect(InputValidator.validateCode('GC-99210', fieldName: 'Reference'), isNull);
      expect(InputValidator.validateCode('C4', fieldName: 'Rice code'), isNull);
      expect(InputValidator.validateCode('asdfgh', fieldName: 'Reference'), isNotNull);
      expect(InputValidator.validateCode('gago', fieldName: 'Reference'), isNotNull);
      expect(InputValidator.validateCode('@@@@', fieldName: 'Reference'), isNotNull);
    });

    test('validatePhone accepts PH numbers and blocks invalid strings', () {
      expect(InputValidator.validatePhone('+63 917 555 0186'), isNull);
      expect(InputValidator.validatePhone('09171234567'), isNull);
      expect(InputValidator.validatePhone('00000000000'), isNotNull);
      expect(InputValidator.validatePhone('asdfghjkl'), isNotNull);
      expect(InputValidator.validatePhone('123'), isNotNull);
    });

    test('validateEmail and numeric validators enforce bounds', () {
      expect(InputValidator.validateEmail('admin@ejbl.ph'), isNull);
      expect(InputValidator.validateEmail('not-an-email'), isNotNull);
      expect(InputValidator.validateEmail('fuck@ejbl.ph'), isNotNull);

      expect(InputValidator.validatePositiveNumber('1250.50', fieldName: 'Amount'), isNull);
      expect(InputValidator.validatePositiveNumber('0', fieldName: 'Amount'), isNotNull);
      expect(InputValidator.validatePositiveNumber('-50', fieldName: 'Amount'), isNotNull);
      expect(InputValidator.validatePositiveNumber('abc', fieldName: 'Amount'), isNotNull);

      expect(InputValidator.validateNonNegativeNumber('0', fieldName: 'Fee', required: true), isNull);
      expect(InputValidator.validateNonNegativeNumber('-1', fieldName: 'Fee', required: true), isNotNull);
    });
  });
}
