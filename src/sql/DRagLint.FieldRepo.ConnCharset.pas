unit DRagLint.FieldRepo.ConnCharset;

{ 2.14 FIELDCLASS314: the narrow or wide class of a text column.

  FireDAC reads a CHAR or VARCHAR column narrow or wide by two character sets: the one of the column and the one of the
  connection. A form that opens with one connection stops with `Type mismatch for field` with another one. The rule of
  TextColumnClass is measured: tests\fieldrepo\FieldClassMeasure.dpr with `text`, result
  tests\fixtures\fieldrepo\class314\textclass.txt.

  The character set of a dataset's connection is taken from the option --charset, else from the DFM: Connection of the dataset
  names a TFDConnection of the form, of an ancestor form or of a data module, and its Params.Strings has a CharacterSet line. A
  connection without that line may get it at run time, so the character set is then unknown; so it is when the unit of the form
  or of the connection names CharacterSet. repo write-dfm and repo read-dfm ask the same finder. }

interface

uses
  DRagLint.FieldRepo.DfmRead;

type
  /// <summary>What the character set of a connection does to text columns.</summary>
  /// <remarks>cckUnknown = not stated; cckNone = the connection has none (NONE); cckUnicode = UTF8 or UNICODE_FSS;
  /// cckNarrow = any other, for example WIN1252.</remarks>
  TConnCharsetKind = (cckUnknown, cckNone, cckNarrow, cckUnicode);

  /// <summary>The character set of the connection of one dataset.</summary>
  TConnCharset = record
    /// <summary>Its effect on text columns.</summary>
    Kind: TConnCharsetKind;
    /// <summary>The name in upper case, NONE for a connection without one; '' = unknown.</summary>
    Name: string;
    /// <summary>Why it is unknown; '' = it is known.</summary>
    Why: string;
  end;

  /// <summary>Finds the character set of the connection of a dataset.</summary>
  /// <remarks>Not thread-safe: one instance per plan. Files are only read; what was read is kept until the instance is
  /// freed.</remarks>
  IConnCharsetFinder = interface
    ['{0B0D7B8E-6E5B-4F0B-9B0C-3E1B7D4C2A61}']
    /// <summary>The character set of the connection a dataset has at run time, as far as the DFM files state it.</summary>
    /// <param name="pForm">The form that has the dataset.</param>
    /// <param name="pDataset">Component name of the dataset.</param>
    /// <returns>The option when one was given, else what the DFM states, else cckUnknown with the reason.</returns>
    function Find(const pForm: TDfmrForm; const pDataset: string): TConnCharset;
  end;

/// <summary>The effect of a named character set.</summary>
/// <param name="pName">A Firebird character set, not case-sensitive; NONE or '' = the connection has none.</param>
/// <returns>cckUnknown with a reason for OCTETS and for a name Firebird does not have.</returns>
function ConnCharsetOf(const pName: string): TConnCharset;

/// <summary>Checks the option --charset.</summary>
/// <param name="pIsGiven">True when the option is on the command line.</param>
/// <param name="pValue">Its value.</param>
/// <returns>'' = correct or not given, else the message for the user.</returns>
function CharsetOptionError(pIsGiven: Boolean; const pValue: string): string;

/// <summary>A finder for one plan.</summary>
/// <param name="pStated">The option --charset; '' = not given, the DFM files are asked.</param>
/// <returns>The finder.</returns>
function NewConnCharsetFinder(const pStated: string): IConnCharsetFinder;

/// <summary>The class FireDAC gives a text column under a connection.</summary>
/// <param name="pNarrow">TStringField for CHAR and VARCHAR, TMemoField for a text blob.</param>
/// <param name="pColumnCharset">Character set of the column; '' = not known.</param>
/// <param name="pConnection">The connection.</param>
/// <returns>pNarrow or its TWide class; '' = not certain, because a character set that decides is unknown, or pNarrow is another
/// class.</returns>
/// <remarks>A CHAR or VARCHAR in NONE is narrow in every connection; the others are wide when the connection is UTF8 or
/// UNICODE_FSS, and narrow in any other one. A connection without a character set gives the columns in UTF8 and UNICODE_FSS wide.
/// A text blob is wide only when the connection is UTF8 or UNICODE_FSS; both memo classes open it.</remarks>
function TextColumnClass(const pNarrow, pColumnCharset: string; const pConnection: TConnCharset): string;

/// <summary>True for TStringField and TWideStringField, of which FireDAC accepts only one for a column.</summary>
/// <param name="pClass">A class name.</param>
/// <returns>False for the memo classes: FireDAC accepts both.</returns>
function IsStringClass(const pClass: string): Boolean;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.Generics.Collections,
  DRagLint.Core.Encoding,
  DRagLint.FieldRepo.DfmReadInherit;

const
  CLASS_STRING = 'TStringField';
  CLASS_WIDE_STRING = 'TWideStringField';
  CLASS_MEMO = 'TMemoField';
  CLASS_WIDE_MEMO = 'TWideMemoField';
  CHARSET_NONE = 'NONE';
  UNICODE_NAMES: array[0..1] of string = ('UTF8', 'UNICODE_FSS');
  { RDB$CHARACTER_SETS of Firebird 4.0 without NONE, OCTETS and the Unicode ones }
  NARROW_NAMES: array[0..46] of string = ('ASCII', 'SJIS_0208', 'EUCJ_0208', 'DOS737', 'DOS437', 'DOS850', 'DOS865', 'DOS860', 'DOS863',
    'DOS775', 'DOS858', 'DOS862', 'DOS864', 'NEXT', 'ISO8859_1', 'ISO8859_2', 'ISO8859_3', 'ISO8859_4', 'ISO8859_5', 'ISO8859_6',
    'ISO8859_7', 'ISO8859_8', 'ISO8859_9', 'ISO8859_13', 'KSC_5601', 'DOS852', 'DOS857', 'DOS861', 'DOS866', 'DOS869', 'CYRL',
    'WIN1250', 'WIN1251', 'WIN1252', 'WIN1253', 'WIN1254', 'WIN1255', 'WIN1256', 'WIN1257', 'WIN1258', 'BIG_5', 'GB_2312', 'KOI8R',
    'KOI8U', 'TIS620', 'GBK', 'GB18030');
  CHARSET_PARAM = 'CharacterSet';
  ANCESTOR_LEVELS = 16;

type
  TConnCharsetFinder = class(TInterfacedObject, IConnCharsetFinder)
  strict private
    FStated: TConnCharset;
    FModules: IDfmrModuleFinder;
    FAncestry: IDfmrAncestry;
    FForms: TDictionary<string, TDfmrForm>;
    FFound: TDictionary<string, TConnCharset>;
    FModuleFiles: TDictionary<string, string>; // folder|root object -> DFM
    function Form(const pFile: string): TDfmrForm;
    function ModuleOf(const pFile, pRoot: string): string;
    function Search(const pForm: TDfmrForm; const pDataset: string): TConnCharset;
    function InForm(const pOwner: TDfmrForm; const pConnection, pUserFile: string): TConnCharset;
  public
    constructor Create(const pStated: string);
    destructor Destroy; override;
    function Find(const pForm: TDfmrForm; const pDataset: string): TConnCharset;
  end;

function UnknownCharset(const pWhy: string): TConnCharset;
begin
  Result.Kind := cckUnknown;
  Result.Name := '';
  Result.Why := pWhy;
end;

function ConnCharsetOf(const pName: string): TConnCharset;
var
  VName: string;
begin
  VName := UpperCase(Trim(pName));
  if VName = '' then
    VName := CHARSET_NONE;
  Result.Name := VName;
  Result.Why := '';
  if VName = CHARSET_NONE then
    Result.Kind := cckNone
  else if MatchStr(VName, UNICODE_NAMES) then
    Result.Kind := cckUnicode
  else if MatchStr(VName, NARROW_NAMES) then
    Result.Kind := cckNarrow
  else
    Result := UnknownCharset(VName + ' is no character set for text in Firebird');
end;

function CharsetOptionError(pIsGiven: Boolean; const pValue: string): string;
begin
  Result := '';
  if pIsGiven then
    if Trim(pValue) = '' then
      Result := 'give the character set of the connection: --charset <name|none>'
    else
      Result := ConnCharsetOf(pValue).Why;
end;

function IsStringClass(const pClass: string): Boolean;
begin
  Result := MatchText(pClass, [CLASS_STRING, CLASS_WIDE_STRING]);
end;

function TextColumnClass(const pNarrow, pColumnCharset: string; const pConnection: TConnCharset): string;
var
  VIsWide: Boolean;
begin
  if (pConnection.Kind = cckUnknown) or not MatchText(pNarrow, [CLASS_STRING, CLASS_MEMO]) then
    Exit('');
  if SameText(pNarrow, CLASS_MEMO) then
    Exit(if pConnection.Kind = cckUnicode then CLASS_WIDE_MEMO else CLASS_MEMO);
  if pConnection.Kind = cckNarrow then
    Exit(CLASS_STRING);
  if pColumnCharset = '' then
    Exit('');
  VIsWide := if pConnection.Kind = cckUnicode then not SameText(pColumnCharset, CHARSET_NONE) else MatchText(pColumnCharset, UNICODE_NAMES);
  Result := if VIsWide then CLASS_WIDE_STRING else CLASS_STRING;
end;

{ TConnCharsetFinder }

constructor TConnCharsetFinder.Create(const pStated: string);
begin
  inherited Create;
  FStated := if pStated = '' then UnknownCharset('') else ConnCharsetOf(pStated);
  FForms := TDictionary<string, TDfmrForm>.Create;
  FFound := TDictionary<string, TConnCharset>.Create;
  FModuleFiles := TDictionary<string, string>.Create;
  FModules := NewDfmrModuleFinder;
end;

destructor TConnCharsetFinder.Destroy;
begin
  FAncestry := nil;
  FModuleFiles.Free;
  FFound.Free;
  FForms.Free;
  inherited Destroy;
end;

function TConnCharsetFinder.Form(const pFile: string): TDfmrForm;
begin
  if FForms.TryGetValue(LowerCase(pFile), Result) then
    Exit;
  Result := LoadDfmForm(pFile);
  FForms.Add(LowerCase(pFile), Result);
end;

{ The DFM with root object pRoot: of the folder of pFile, else of a unit the form uses. '' = none or two. }
function TConnCharsetFinder.ModuleOf(const pFile, pRoot: string): string;
var
  VFile, VFound, VFolder, VKey: string;
  VCount: Integer;
begin
  VFolder := TPath.GetDirectoryName(TPath.GetFullPath(pFile));
  VKey := LowerCase(VFolder + '|' + pRoot);
  if FModuleFiles.TryGetValue(VKey, Result) then
    Exit;
  VFound := '';
  VCount := 0;
  for VFile in TDirectory.GetFiles(VFolder, '*.dfm') do
    if SameText(ReadDfmRootHead(VFile).Name, pRoot) then
    begin
      Inc(VCount);
      VFound := VFile;
    end;
  if VCount = 0 then
    Exit(FModules.ModuleFile(pFile, pRoot)); // depends on the uses clause of this form; the module finder keeps what it read
  Result := if VCount = 1 then VFound else '';
  FModuleFiles.Add(VKey, Result);
end;

{ True when the unit beside a DFM names CharacterSet: the code may set another one than the DFM states. }
function UnitNamesCharset(const pDfm: string): Boolean;
var
  VPas: string;
begin
  VPas := ChangeFileExt(pDfm, '.pas');
  Result := TFile.Exists(VPas) and ContainsText(TSourceFile.ReadAllText(VPas), CHARSET_PARAM);
end;

{ The character set the connection component states in the form or in the nearest ancestor form that states one. }
function TConnCharsetFinder.InForm(const pOwner: TDfmrForm; const pConnection, pUserFile: string): TConnCharset;
var
  VForm: TDfmrForm;
  VPair: TDfmrPair;
  VFile: string;
  VLevel: Integer;
begin
  VForm := pOwner;
  for VLevel := 0 to ANCESTOR_LEVELS do
  begin
    for VPair in VForm.Charsets do
      if SameText(VPair.Name, pConnection) then
      begin
        for VFile in [VForm.FileName, pOwner.FileName, pUserFile] do
          if UnitNamesCharset(VFile) then
            Exit(UnknownCharset(Format('%s names CharacterSet in its code', [ExtractFileName(ChangeFileExt(VFile, '.pas'))])));
        Exit(ConnCharsetOf(VPair.Value));
      end;
    VFile := FAncestry.AncestorFile(VForm.FileName);
    if VFile = '' then
      Break;
    VForm := Form(VFile);
  end;
  Result := UnknownCharset(Format('the connection %s states no CharacterSet in %s', [pConnection, ExtractFileName(pOwner.FileName)]));
end;

function TConnCharsetFinder.Search(const pForm: TDfmrForm; const pDataset: string): TConnCharset;
var
  VDataset: TDfmrDataset;
  VModule, VFile: string;
  VDot: Integer;
begin
  if FAncestry = nil then
    FAncestry := NewDfmrAncestry(Form, FModules);
  if not FAncestry.FindDataset(pForm, pDataset, VDataset) or (VDataset.Connection = '') then
    Exit(UnknownCharset('the DFM does not name its connection'));
  VDot := VDataset.Connection.LastIndexOf('.');
  if VDot < 0 then
    Exit(InForm(pForm, VDataset.Connection, pForm.FileName));
  VModule := VDataset.Connection.Substring(0, VDot);
  VFile := ModuleOf(pForm.FileName, VModule);
  if VFile = '' then
    Exit(UnknownCharset(Format('the data module %s of the connection is not found', [VModule])));
  Result := InForm(Form(VFile), VDataset.Connection.Substring(VDot + 1), pForm.FileName);
end;

function TConnCharsetFinder.Find(const pForm: TDfmrForm; const pDataset: string): TConnCharset;
var
  VKey: string;
begin
  if FStated.Kind <> cckUnknown then
    Exit(FStated);
  VKey := LowerCase(pForm.FileName + '|' + pDataset);
  if FFound.TryGetValue(VKey, Result) then
    Exit;
  try
    Result := Search(pForm, pDataset);
  except
    on E: EDfmReadError do
      Result := UnknownCharset(E.Message);
  end;
  FFound.Add(VKey, Result);
end;

function NewConnCharsetFinder(const pStated: string): IConnCharsetFinder;
begin
  Result := TConnCharsetFinder.Create(pStated);
end;

end.
