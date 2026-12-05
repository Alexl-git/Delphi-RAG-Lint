unit ancestor;

{ missing-const-param POSITIVE CONTROL (v167 AUTOFIX-FIX): a class whose heritage
  list names ONE class ancestor (also `class sealed(..)`) implements no interface
  of its own -- the fix still applies on both headers. }

interface

uses
  System.Classes;

type
  TNamed = class(TPersistent)
  public
    function Tag(const S: string): string;
  end;

  TBox = class sealed(TObject)
  public
    function Tag(const S: string): string;
  end;

implementation

function TNamed.Tag(const S: string): string;
begin
  Result := '<' + S + '>';
end;

function TBox.Tag(const S: string): string;
begin
  Result := '[' + S + ']';
end;

end.
