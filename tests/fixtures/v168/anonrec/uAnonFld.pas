unit uAnonFld;

{ 1.68 EXT168-PARSE: the class-field twin of uAnon.GVar -- an anonymous record type on a FIELD. }

interface

type
  THolder = class
  public
    FData: record
      DA: Integer;
      DB: string;
    end;
    FPlain: Integer;
  end;

implementation

end.