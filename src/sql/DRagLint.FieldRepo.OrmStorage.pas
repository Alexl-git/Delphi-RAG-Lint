unit DRagLint.FieldRepo.OrmStorage;

{ 2.14 lane DATASVC314: which unit of a project declares IThreadStorage. Up to 2.13 the generated IuMicObject did, and every client compiled
  FireDAC in for it. The base units are files of the project, so both layouts stay possible. }

interface

uses
  DRagLint.FieldRepo.OrmUses;

/// <summary>The unit the generated text takes IThreadStorage from.</summary>
/// <param name="pDirs">The folders of the run; the folder above each one counts too.</param>
/// <param name="pResolver">The index, for an IuMicObject in another folder; nil = none.</param>
/// <param name="pPublicBase">Whether the run writes the public base units. Decides when neither IuMicObject nor uMicThreadStorage is found.</param>
/// <returns>ORM_OBJECT_UNIT when IuMicObject declares it, ORM_STORAGE_UNIT when it does not or when both units are still to be written.</returns>
function OrmStorageUnit(const pDirs: TArray<string>; const pResolver: TOrmUnitResolver; pPublicBase: Boolean): string;

/// <summary>A uMicThreadStorage of 2.13 or older beside an IuMicObject that no longer declares IThreadStorage: together they do not
/// compile.</summary>
/// <param name="pDirs">As OrmStorageUnit.</param>
/// <param name="pStorageUnit">The answer of OrmStorageUnit.</param>
/// <returns>The line to show, with the file; '' when the two fit.</returns>
function OrmOldStorageProblem(const pDirs: TArray<string>; const pStorageUnit: string): string;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DRagLint.Core.Encoding,
  DRagLint.FieldRepo.OrmPublicBase,
  DRagLint.FieldRepo.OrmStreamForm;

function DeclaresStorage(const pFileName: string): Boolean;
begin
  Result:= TRegEx.IsMatch(CodeOnly(ReadSourceFileText(pFileName)), '(?i)\bIThreadStorage\s*=');
end;

function OrmStorageUnit(const pDirs: TArray<string>; const pResolver: TOrmUnitResolver; pPublicBase: Boolean): string;
begin
  var ObjectFile: string:= OrmBaseUnitFile(ORM_OBJECT_UNIT, pDirs);
  if (ObjectFile = '') and Assigned(pResolver) then
    ObjectFile:= pResolver(ORM_UNIT_FILE_QUERY + ORM_OBJECT_UNIT);
  if ObjectFile <> '' then
    Exit(if DeclaresStorage(ObjectFile) then ORM_OBJECT_UNIT else ORM_STORAGE_UNIT);
  var StorageFile: string:= OrmBaseUnitFile(ORM_STORAGE_UNIT, pDirs);
  if StorageFile <> '' then
    Exit(if DeclaresStorage(StorageFile) then ORM_STORAGE_UNIT else ORM_OBJECT_UNIT);
  Result:= if pPublicBase then ORM_STORAGE_UNIT else ORM_OBJECT_UNIT;
end;

function OrmOldStorageProblem(const pDirs: TArray<string>; const pStorageUnit: string): string;
begin
  Result:= '';
  if pStorageUnit <> ORM_STORAGE_UNIT then
    Exit;
  var StorageFile: string:= OrmBaseUnitFile(ORM_STORAGE_UNIT, pDirs);
  if (StorageFile <> '') and not DeclaresStorage(StorageFile) then
    Result:= StorageFile + ': WARNING, it takes IThreadStorage from ' + ORM_OBJECT_UNIT + ', which does not declare it: delete it and run ' +
      'gen-dataservice again';
end;

end.