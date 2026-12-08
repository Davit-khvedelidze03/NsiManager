import { Sp122Field } from './sp122';

/**
 * ველის ტიპი:
 *   wagon   — 8-ნიშნა ვაგონის ნომერი
 *   decimal — რიცხვი, მაქს. 2 ათწილადით
 *   integer — მთელი რიცხვი
 *   text    — ტექსტი
 */
export type FieldKind = 'wagon' | 'decimal' | 'integer' | 'numericText' | 'text';

export interface FieldDef {
  key: Sp122Field;
  label: string;
  code?: string;
  labelRu?: string;
  kind: FieldKind;
  required?: boolean;
  maxLength?: number;
  maxIntegerDigits?: number;
  /** ფორმაში ორი სვეტის სიგანე */
  wide?: boolean;
}

/** ველები იმ თანმიმდევრობით, როგორც ფორმასა და ცხრილში ჩანს. */
export const SP122_FIELDS: FieldDef[] = [
  { key: 'ng', label: 'ვაგონის ნომრის ქვედა ზღვარი', labelRu: 'Нижняя граница диапазона номеров вагонов', kind: 'wagon', required: true, maxLength: 8 },
  { key: 'vg', label: 'ვაგონის ნომრის ზედა ზღვარი', labelRu: 'Верхняя граница диапазона номеров вагонов', kind: 'wagon', required: true, maxLength: 8 },
  { key: 'kol', label: 'ღერძების რაოდენობა', labelRu: 'Количество осей', kind: 'numericText', required: true, maxLength: 10, maxIntegerDigits: 2 },
  { key: 'ves', label: 'ტარას წონა', labelRu: 'Масса тары', kind: 'decimal', required: true, maxIntegerDigits: 4 },
  { key: 'udl', label: 'პირობითი სიგრძე', labelRu: 'Условная длина', kind: 'numericText', required: true, maxLength: 10, maxIntegerDigits: 3 },
  { key: 'dm', label: 'ფიზიკური სიგრძე (მმ)', labelRu: 'Длина, мм', kind: 'numericText', required: true, maxLength: 10, maxIntegerDigits: 5 },
  { key: 'prg', label: 'ტვირთამწეობის ზღვარი', labelRu: 'Грузоподъёмность', kind: 'integer', maxIntegerDigits: 4 },
  {
    key: 'utv',
    label: 'ვაგონის პირობითი ტიპის კოდი', labelRu: 'Код типа',
    kind: 'numericText',
    required: true,
    maxLength: 10,
  },
  { key: 'rod', label: 'ვაგონის სახეობა', labelRu: 'Учётный род вагона', kind: 'numericText', required: true, maxLength: 10, maxIntegerDigits: 2 },
  { key: 'spec', label: 'სპეციალიზაცია', labelRu: 'Специализация', kind: 'integer', maxIntegerDigits: 3 },
  { key: 'negab', label: 'არაგაბარიტულობა', labelRu: 'Негабаритность', kind: 'integer', maxIntegerDigits: 2 },
  { key: 'nSlujb', code: 'n_slujb', label: 'მომსახურების ვადა', labelRu: 'Срок службы', kind: 'integer', maxIntegerDigits: 4 },
  { key: 'nazGr', code: 'naz_gr', label: 'დამატებითი მახასიათებელი (ქართულად)', labelRu: 'Дополнительная характеристика (на грузинском)', kind: 'text', wide: true },
  { key: 'nazRus', code: 'naz_rus', label: 'დამატებითი მახასიათებელი (რუსულად)', labelRu: 'Дополнительная характеристика (на русском)', kind: 'text', wide: true },
];
