# اجتماعات الترانيم: المطلوب من الباك إند

> 🆕 **فيه تحديث جديد مطلوب:** [التحديث ٢: الاجتماع اللي اتعمل من غير نت + ربط الاجتماعات بالحساب](#update-2). الأقسام من ١ لـ ٧ بتشرح اللي اتعمل بالفعل.

> **لمطوّر الـ Laravel.** الملف ده فيه فكرة الميزة، واللوجيك خطوة بخطوة، وشكل الـ API اللي التطبيق مستنيه بالظبط، وكود Laravel جاهز تقدر تبدأ منه.
> الحتة دي في التطبيق خلصت ومستنية الـ endpoints بس. التطبيق بيكلّم السيرفر على `{API_BASE_URL}/meetings…`، والـ base الحالي `http://192.168.0.47:8000/api/v1`.

---

## ١. الفكرة في سطرين

الخادم بيعمل **اجتماع ترانيم** على التطبيق: اسم وتاريخ ومكان، وقائمة ترانيم بترتيب معيّن. بعدها بيطلّع **QR**، والحضور بيعملوا له سكان فتظهر عندهم نفس الترانيم بنفس الترتيب.

المطلوب من السيرفر:
1. **كود دخول من ٤ حروف** (مثلًا `7K3F`)، علشان اللي مش عارف يعمل سكان يكتب الكود.
2. **"إحنا بنرنم أنهي ترنيمة دلوقتي"**: لما المنظّم يقلب للترنيمة اللي بعدها، كل الحضور يتنقلوا معاه في خلال ثواني.

---

## ٢. ليه السيرفر دوره صغير؟

الـ QR نفسه فيه **كل بيانات الاجتماع** على شكل JSON: الاسم، وأرقام الترانيم بالترتيب، والتاريخ… فاللي يعمل سكان بياخد الاجتماع كامل **من غير نت**.

```json
{"quwwati":1,"n":"اجتماع شباب الجمعة","h":[12,5,880],"d":"2026-11-20","t":"19:00",
 "y":0,"c":0,"p":"القاعة الكبيرة","o":"…","k":"7K3F","l":1}
```

| مفتاح | معناه |
|---|---|
| `n` | اسم الاجتماع |
| `h` | أرقام الترانيم بالترتيب (id الترنيمة في التطبيق) |
| `d` / `t` | التاريخ / الوقت |
| `y` / `c` | نوع الاجتماع / لونه |
| `p` / `o` | المكان / ملاحظات |
| `k` | **كود السيرفر** (موجود بس لو السيرفر رد وقت الإنشاء) |
| `l` | ١ = المنظّم هو اللي بيحرّك الترانيم |
| `i` | **uid**: رقم الاجتماع الثابت، بيتعمل على موبايل المنظّم وموجود في الـ QR **من الأول حتى من غير نت** (اقرا [التحديث ٢](#update-2)) |

يعني السيرفر **مش** مسؤول إنه يوصّل الترانيم للناس. هو مسؤول عن حاجتين بس: **الكود**، و**رقم الترنيمة الحالية**.
ولو السيرفر واقع أو مفيش نت، التطبيق بيكمّل عادي من الـ QR وبيقف التتبّع اللايف بس، من غير ما يظهر أي error للمستخدم.

> **أرقام الترانيم (ids):** دي أرقام الترانيم المتخزنة جوه التطبيق (١ لحد ١٩٧٥، ونفس أرقام التطبيق القديم). السيرفر **مش محتاج جدول ترانيم**، بيخزن الأرقام كـ array بس.

---

## ٣. اللوجيك خطوة بخطوة

```
 المنظّم (Host)                    السيرفر                         الحاضر (Attendee)
 ─────────────                    ───────                         ─────────────────
 ١) يعمل الاجتماع ويرتّب الترانيم
    POST /meetings  ───────────►  يخزن الاجتماع
                                  يولّد code + host_token
                    ◄───────────  {code:"7K3F", host_token:"…"}
    يحفظ التوكن عنده (سرّي)
    ويحط الكود في الـ QR
                                                                  ٢) يعمل سكان للـ QR
                                                                     (الترانيم وصلت من الـ QR)
                                                                  — أو يكتب الكود:
                                  ◄──────────────────────────────    GET /meetings/7K3F
                                  ──────────────────────────────►    الاجتماع كامل

 ٣) يفتح ترنيمة / يدوس "التالية"
    PUT /meetings/7K3F/current
    X-Host-Token: …
    {current: 2, hymn_id: 880} ──► يتأكد من التوكن
                                  يخزن current = 2
                                                                  ٤) كل ٤ ثواني وهو فاتح الاجتماع:
                                  ◄──────────────────────────────    GET /meetings/7K3F/current
                                  ──────────────────────────────►    {current: 2, hymn_id: 880}
                                                                     التطبيق ينقله للترنيمة ٣

 ٥) لو عدّل الترتيب أو زوّد ترانيم
    PUT /meetings/7K3F  ───────►  يحدّث البيانات
```

### مين المنظّم؟ (التوكن)
- **مفيش تسجيل دخول** للميزة دي، علشان أي خادم يقدر يستخدمها بسرعة.
- عند الإنشاء، السيرفر بيرجّع `host_token` (نص عشوائي طويل) **مرة واحدة بس**. التطبيق بيحفظه، ويبعته في header اسمه `X-Host-Token` مع أي تعديل.
- أي `PUT` من غير التوكن الصح بيرجع **403**. كده محدش غير المنظّم يقدر يقلب الترانيم أو يعدّل الاجتماع.
- السيرفر يخزن **hash** للتوكن (sha256)، مش التوكن نفسه، ويقارن بـ `hash_equals`.

### `current` و `hymn_id` (ليه الاتنين؟)
- `current` = **مكان** الترنيمة في الترتيب، ويبدأ من ٠. ده اللي الحاضر بيتنقل له.
- `hymn_id` = **رقم** الترنيمة نفسها. ده ضمان: لو المنظّم عدّل الترتيب وفيه حاضر لسه معاه الترتيب القديم، رقم الترنيمة بيحدد هي أنهي واحدة بالظبط.
- **قاعدة السيرفر:** لو `hymns[current] == hymn_id` خلاص. لو لأ، دوّر على `hymn_id` جوه `hymns` واستخدم مكانه. ولو مش موجود خالص، رجّع **422**.

### الكود
- ٤ حروف/أرقام كابيتال من غير الحروف اللي بتتلخبط (`0 O 1 I`):
  `ABCDEFGHJKLMNPQRSTUVWXYZ23456789`
- لازم يكون **unique**. ولّد كود، ولو موجود ولّد غيره.
- التطبيق ممكن يبعت الكود small letters، فاعمل له `strtoupper`.

---

## ٤. الـ Endpoints (الشكل اللي التطبيق مستنيه)

كل الردود JSON، والبيانات جوه `data`. التطبيق بيبعت دايمًا `Accept: application/json`.

### البيانات

| الحقل | النوع | ملاحظات |
|---|---|---|
| `code` | string(4) | بيولّده السيرفر |
| `name` | string ≤ 120 | **مطلوب** |
| `type` | int 0–5 | نوع الاجتماع (index في قائمة التطبيق) |
| `date` | `YYYY-MM-DD` | |
| `time` | `HH:MM` | ٢٤ ساعة |
| `place` | string ≤ 120 | ممكن فاضي |
| `notes` | string ≤ 500 | ممكن فاضي |
| `color` | int 0–4 | |
| `hymns` | int[] (١–١٠٠) | **مطلوب**، أرقام الترانيم بالترتيب |
| `host_controls` | bool | المنظّم بيحرّك الترانيم للكل |
| `current` | int | مكان الترنيمة الحالية (من ٠) |
| `host_token` | string | سرّي، بيرجع **مرة واحدة** عند الإنشاء |

### `POST /meetings`: إنشاء
Body: كل الحقول ما عدا `code` و `host_token`. التطبيق بيبعت `current` كمان، تجاهله واعتبره ٠.
```json
{ "name": "اجتماع شباب الجمعة", "type": 0, "date": "2026-11-20", "time": "19:00",
  "place": "", "notes": "", "color": 0, "hymns": [12, 5, 880], "host_controls": true, "current": 0 }
```
**201**
```json
{ "data": { "code": "7K3F", "host_token": "f1c0…(48 حرف)", "current": 0 } }
```

### `GET /meetings/{code}`: الدخول بالكود
**200**: كل الحقول **ما عدا** `host_token`. كود مش موجود يرجّع **404**.
```json
{ "data": { "code": "7K3F", "name": "اجتماع شباب الجمعة", "type": 0, "date": "2026-11-20",
  "time": "19:00", "place": "", "notes": "", "color": 0, "hymns": [12, 5, 880],
  "host_controls": true, "current": 1, "updated_at": "2026-11-20T19:12:03Z" } }
```

### `PUT /meetings/{code}`: المنظّم بيعدّل
Header `X-Host-Token`. الـ body زي الإنشاء. توكن غلط يرجّع **403**.
لو `current` بقى أكبر من عدد الترانيم بعد التعديل، رجّعه ٠. الرد **200** بنفس شكل `GET`.

### `GET /meetings/{code}/current`: الحضور بيسألوا كل ٤ ثواني
لازم يكون **خفيف جدًا**، لأن كل حاضر بيطلبه كل ٤ ثواني.
```json
{ "data": { "current": 1, "hymn_id": 5, "updated_at": "2026-11-20T19:12:03Z" } }
```

### `PUT /meetings/{code}/current`: المنظّم قلب الترنيمة
Header `X-Host-Token`. Body: `{ "current": 1, "hymn_id": 5 }`.
الرد **200** بنفس شكل `GET /current`. توكن غلط يرجّع **403**. ترنيمة مش في الاجتماع ترجّع **422**.

### الأخطاء
شكل Laravel العادي `{ "message": "…", "errors": {…} }`، والتطبيق بيقرا `message` وبيترجم الشائع منها. الأكواد المهمة: **404** (كود غلط)، **403** (توكن غلط)، **422** (validation)، **429** (rate limit).

---

## ٥. كود Laravel جاهز

### Migration
```php
// database/migrations/xxxx_create_meetings_table.php
Schema::create('meetings', function (Blueprint $t) {
    $t->id();
    $t->char('code', 4)->unique();
    $t->char('host_token', 64);                 // sha256 للتوكن
    $t->string('name', 120);
    $t->unsignedTinyInteger('type')->default(0);
    $t->date('date')->nullable();
    $t->string('time', 5)->nullable();
    $t->string('place', 120)->nullable();
    $t->string('notes', 500)->nullable();
    $t->unsignedTinyInteger('color')->default(0);
    $t->json('hymns');
    $t->boolean('host_controls')->default(true);
    $t->unsignedSmallInteger('current')->default(0);
    $t->timestamps();
});
```
> `place` و`notes` خليهم `nullable`، لأن middleware `ConvertEmptyStringsToNull` بتحوّل `""` لـ `null`.

### Model
```php
// app/Models/Meeting.php
class Meeting extends Model
{
    protected $fillable = ['code', 'host_token', 'name', 'type', 'date', 'time',
        'place', 'notes', 'color', 'hymns', 'host_controls', 'current'];
    protected $hidden = ['host_token'];
    protected $casts = ['hymns' => 'array', 'host_controls' => 'boolean', 'date' => 'date'];

    public static function newCode(): string
    {
        $abc = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
        do {
            $code = '';
            for ($i = 0; $i < 4; $i++) $code .= $abc[random_int(0, strlen($abc) - 1)];
        } while (static::where('code', $code)->exists());
        return $code;
    }

    public function toApp(): array
    {
        return [
            'code' => $this->code, 'name' => $this->name, 'type' => $this->type,
            'date' => $this->date?->format('Y-m-d'), 'time' => $this->time,
            'place' => $this->place ?? '', 'notes' => $this->notes ?? '',
            'color' => $this->color, 'hymns' => $this->hymns,
            'host_controls' => $this->host_controls, 'current' => $this->current,
            'updated_at' => $this->updated_at?->toIso8601ZuluString(),
        ];
    }

    public function currentPayload(): array
    {
        return ['current' => $this->current,
                'hymn_id' => $this->hymns[$this->current] ?? null,
                'updated_at' => $this->updated_at?->toIso8601ZuluString()];
    }
}
```

### Controller
```php
// app/Http/Controllers/Api/V1/MeetingController.php
class MeetingController extends Controller
{
    private function rules(): array
    {
        return [
            'name' => 'required|string|max:120',
            'type' => 'nullable|integer|between:0,5',
            'date' => 'nullable|date_format:Y-m-d',
            'time' => 'nullable|date_format:H:i',
            'place' => 'nullable|string|max:120',
            'notes' => 'nullable|string|max:500',
            'color' => 'nullable|integer|between:0,4',
            'hymns' => 'required|array|min:1|max:100',
            'hymns.*' => 'integer|min:1',
            'host_controls' => 'nullable|boolean',
        ];
    }

    private function find(string $code): Meeting
    {
        return Meeting::where('code', strtoupper($code))->firstOrFail();   // 404
    }

    /** المنظّم بس: التوكن لازم يطابق */
    private function owned(Request $r, string $code): Meeting
    {
        $m = $this->find($code);
        $ok = hash_equals($m->host_token, hash('sha256', (string) $r->header('X-Host-Token')));
        abort_unless($ok, 403, 'Forbidden.');
        return $m;
    }

    public function store(Request $r)
    {
        $data = $r->validate($this->rules());
        $token = Str::random(48);
        $m = Meeting::create($data + [
            'code' => Meeting::newCode(),
            'host_token' => hash('sha256', $token),
            'current' => 0,
        ]);
        return response()->json(['data' => [
            'code' => $m->code, 'host_token' => $token, 'current' => 0,
        ]], 201);
    }

    public function show(string $code)
    {
        return ['data' => $this->find($code)->toApp()];
    }

    public function update(Request $r, string $code)
    {
        $m = $this->owned($r, $code);
        $m->fill($r->validate($this->rules()));
        if ($m->current >= count($m->hymns)) $m->current = 0;
        $m->save();
        Cache::forget("meeting:{$m->code}:current");
        return ['data' => $m->toApp()];
    }

    public function current(string $code)
    {
        $code = strtoupper($code);
        $payload = Cache::remember("meeting:$code:current", 2,
            fn () => $this->find($code)->currentPayload());
        return ['data' => $payload];
    }

    public function setCurrent(Request $r, string $code)
    {
        $m = $this->owned($r, $code);
        $v = $r->validate([
            'current' => 'required|integer|min:0',
            'hymn_id' => 'nullable|integer',
        ]);
        $i = $v['current'];
        // hymn_id هو الضمان: لو المكان مش مطابق، دوّر على الترنيمة نفسها
        if (isset($v['hymn_id']) && ($m->hymns[$i] ?? null) !== $v['hymn_id']) {
            $found = array_search($v['hymn_id'], $m->hymns, true);
            if ($found !== false) $i = $found;
        }
        if ($i >= count($m->hymns)) {
            throw ValidationException::withMessages(['current' => 'الترنيمة دي مش في الاجتماع']);
        }
        $m->update(['current' => $i]);
        Cache::forget("meeting:{$m->code}:current");
        return ['data' => $m->currentPayload()];
    }
}
```

### Routes
```php
// routes/api.php جوه group الـ v1
Route::post('meetings', [MeetingController::class, 'store'])->middleware('throttle:20,1');
Route::get('meetings/{code}', [MeetingController::class, 'show'])->middleware('throttle:60,1');
Route::put('meetings/{code}', [MeetingController::class, 'update']);
Route::get('meetings/{code}/current', [MeetingController::class, 'current']);   // ⚠️ اقرا الملاحظة
Route::put('meetings/{code}/current', [MeetingController::class, 'setCurrent']);
```

> ⚠️ **الـ rate limit على `GET /current`:** الحضور غالبًا على **واي فاي الكنيسة**، يعني كلهم طالعين من **نفس الـ IP**. كل حاضر بيعمل ١٥ طلب في الدقيقة، فلو فيه ٤٠ حاضر يبقى ٦٠٠ طلب في الدقيقة من IP واحد.
> **متحطش** `throttle:60,1` على الـ endpoint ده. سيبه من غير throttle، أو اعمل limiter بالكود نفسه: `Limit::perMinute(30)->by($request->ip().'|'.$code)`.
> الـ `Cache::remember` لمدة ثانيتين بيخلي الضغط على الداتابيز تقريبًا صفر.

### تنظيف الاجتماعات القديمة (اختياري)
```php
// routes/console.php (Laravel 11) أو Kernel::schedule
Schedule::call(fn () => Meeting::where('date', '<', now()->subDays(30))->delete())->daily();
```

---

## ٦. اختبار سريع بـ curl

```bash
B=http://192.168.0.47:8000/api/v1

# إنشاء
curl -s -X POST $B/meetings -H 'Accept: application/json' -H 'Content-Type: application/json' \
  -d '{"name":"تجربة","date":"2026-11-20","time":"19:00","hymns":[3,15,1],"host_controls":true}'
# → {"data":{"code":"7K3F","host_token":"TOKEN","current":0}}

# الدخول بالكود
curl -s $B/meetings/7k3f -H 'Accept: application/json'

# المنظّم يقلب للترنيمة التالتة
curl -s -X PUT $B/meetings/7K3F/current -H 'Accept: application/json' -H 'Content-Type: application/json' \
  -H 'X-Host-Token: TOKEN' -d '{"current":2,"hymn_id":1}'

# الحاضر يسأل
curl -s $B/meetings/7K3F/current -H 'Accept: application/json'
# → {"data":{"current":2,"hymn_id":1,"updated_at":"…"}}

# توكن غلط → 403
curl -s -o /dev/null -w '%{http_code}\n' -X PUT $B/meetings/7K3F/current \
  -H 'Accept: application/json' -H 'Content-Type: application/json' -H 'X-Host-Token: x' -d '{"current":0}'
```

---

## ٧. Checklist قبل ما تقول خلصت

- [ ] `POST /meetings` يرجّع **201** وفيه `code` (٤ حروف) و `host_token`.
- [ ] الكود unique ومن غير `0 O 1 I`، والـ `GET` بيقبله small أو capital.
- [ ] `GET /meetings/{code}` **مايرجّعش** `host_token`، وكود غلط يرجّع **404**.
- [ ] أي `PUT` من غير توكن صح يرجّع **403**.
- [ ] `PUT /current` بيصحّح المكان من `hymn_id` لو الترتيب اتغيّر، وترنيمة مش موجودة ترجّع **422**.
- [ ] `GET /current` سريع ومفيش عليه throttle بالـ IP بس.
- [ ] `place`/`notes` الفاضيين بيرجعوا `""` مش `null`.
- [ ] الـ endpoints ظاهرة في الـ Swagger (`/docs/api`).

لما تخلص، ابعت للفريق، وإحنا هنشغّل التستات بتاعة التطبيق على السيرفر الحقيقي.

---

<a id="update-2"></a>
# التحديث ٢: المطلوب دلوقتي

فيه جزئين:
- **أ) الاجتماع اللي اتعمل من غير نت.** ده **bug** ظاهر للمستخدمين، والتطبيق جاهز من ناحيته ومستني الباك إند.
- **ب) ربط الاجتماعات بالحساب.** علشان الاجتماعات متضيعش لو حد مسح التطبيق أو غيّر الموبايل، ومتتراكمش على الموبايل.

---

## أ) الاجتماع اللي اتعمل من غير نت

### المشكلة
1. المنظّم عمل الاجتماع وهو **مفيش عنده نت**، فالـ QR طلع **من غير كود**، لأن السيرفر ماردّش.
2. الحاضر عمل سكان، وبقى عنده الترانيم بس **مفيش أي حاجة يدوّر بيها على الاجتماع في السيرفر**.
3. النت رجع عند الاتنين، والمنظّم قلب الترنيمة، والحاضر **ماتنقلش**. الاجتماع اتعمل على السيرفر بكود جديد، بس الحاضر مايعرفش الكود ده.

### الحل
كل اجتماع ليه **uid ثابت** بيتعمل على موبايل المنظّم لحظة الإنشاء، حتى من غير نت، وبيدخل في الـ QR من الأول (مفتاح `i`).
- المنظّم: التطبيق بيحفظ أي تغيير ماوصلش للسيرفر، ويعيد المحاولة لوحده لما النت يرجع. ده بيحصل لما التطبيق يفتح، ولما يرجع من الخلفية، وكل ١٥ ثانية.
- الحاضر: لو معندوش كود، بيسأل السيرفر **بالـ uid**. أول ما المنظّم يتصل والاجتماع يتعمل على السيرفر، الحاضر يلاقيه، ويعرف الكود، ويتنقل معاه.

```
 المنظّم (من غير نت)                        السيرفر                    الحاضر
 يعمل الاجتماع: uid=k3x9… token=Ab12…
 QR فيه i=k3x9… (من غير k)
                                                                     سكان ← عنده uid
                                                                     GET /meetings/k3x9…/current
                                       ◄──────────────────────────  404 (لسه مااتعملش) ← يستنى ويعيد
 يقلب للترنيمة ٣ ← متخزنة "لسه ماتبعتتش"
 ── النت رجع ──
 POST /meetings {uid, host_token, current:2, …}
                              ──────►  يعمل الاجتماع بالـ uid
                              ◄──────  {code:"7K3F", …}
                                                                     GET /meetings/k3x9…/current
                                       ──────────────────────────►  {current:2, code:"7K3F"} ✓
```

### التغييرات المطلوبة

**١) عمود `uid` في جدول meetings**
```php
Schema::table('meetings', function (Blueprint $t) {
    $t->string('uid', 64)->nullable()->unique()->after('code');
});
```

**٢) `POST /meetings` يقبل `uid` و `host_token` و `current` من التطبيق**
- `uid`: string من ٨ لـ ٦٤ حرف، `[A-Za-z0-9_-]`.
- `host_token`: string من ٣٢ لـ ١٢٨ حرف. التطبيق بيعمله على الموبايل علشان الطلب يتعاد من غير مشاكل. لو مش موجود، ولّد واحد زي دلوقتي.
- `current`: مكان الترنيمة اللي المنظّم وصل لها وهو من غير نت. لو أكبر من عدد الترانيم، خليه ٠.
- **الطلب لازم يكون idempotent:** لو الـ `uid` موجود قبل كده، معناها إن الطلب اتبعت مرتين، لأن النت قطع قبل ما الرد يوصل.
  - التوكن مطابق: رجّع **200** بنفس الاجتماع وكوده، و**ماتعملش اجتماع تاني**.
  - التوكن مش مطابق: رجّع **409**.

**٣) البحث بالكود أو بالـ uid**
كل الـ endpoints اللي فيها `{code}` تقبل الكود (٤ حروف) **أو** الـ uid (أطول من ٤). مفيش لخبطة بين الاتنين لأن الطول مختلف.
```php
private function find(string $key): Meeting
{
    return strlen($key) === 4
        ? Meeting::where('code', strtoupper($key))->firstOrFail()
        : Meeting::where('uid', $key)->firstOrFail();
}
```

**٤) `GET /meetings/{key}/current` يرجّع الكود كمان**
علشان الحاضر اللي دخل بالـ uid يعرف الكود ويحفظه.
```json
{ "data": { "current": 2, "hymn_id": 1, "code": "7K3F", "updated_at": "…" } }
```
> لو حاطط `Cache::remember` على `current`، خلّي الكاش بمفتاح الاجتماع نفسه (`meeting:{id}:current`)، مش بالكود أو الـ uid، علشان الاتنين يشوفوا نفس القيمة. وامسحه في أي `PUT`.

**٥) تصحيح `hymn_id` بدل 422**
حاليًا لو `hymn_id` مش مطابق لمكان الترنيمة، السيرفر بيرجّع 422. المطلوب زي ما في القسم ٣: دوّر على `hymn_id` جوه `hymns` واستخدم مكانه. ولو الترنيمة مش موجودة خالص، ساعتها رجّع 422.

### الكود (التغييرات بس)
```php
// rules() — زوّد:
'uid'        => 'nullable|string|min:8|max:64|regex:/^[A-Za-z0-9_-]+$/',
'host_token' => 'nullable|string|min:32|max:128',
'current'    => 'nullable|integer|min:0',

public function store(Request $r)
{
    $data = $r->validate($this->rules());
    $token = $data['host_token'] ?? Str::random(48);
    unset($data['host_token']);

    if (!empty($data['uid']) && ($old = Meeting::where('uid', $data['uid'])->first())) {
        // نفس الطلب اتبعت تاني (النت قطع قبل الرد)
        abort_unless(hash_equals($old->host_token, hash('sha256', $token)), 409, 'Conflict.');
        return response()->json(['data' => [
            'code' => $old->code, 'host_token' => $token, 'current' => $old->current,
        ]]);
    }

    $current = (int) ($data['current'] ?? 0);
    if ($current >= count($data['hymns'])) $current = 0;

    $m = Meeting::create(array_merge($data, [
        'code' => Meeting::newCode(),
        'host_token' => hash('sha256', $token),
        'current' => $current,
    ]));
    return response()->json(['data' => [
        'code' => $m->code, 'host_token' => $token, 'current' => $m->current,
    ]], 201);
}

// currentPayload() — زوّد الكود:
return ['current' => $this->current, 'hymn_id' => $this->hymns[$this->current] ?? null,
        'code' => $this->code, 'updated_at' => $this->updated_at?->toIso8601ZuluString()];
```

### اختبار
```bash
B=http://192.168.0.47:8000/api/v1; U=test-uid-12345678; T=0123456789abcdef0123456789abcdef
J='-H Accept:application/json -H Content-Type:application/json'

curl -s $B/meetings/$U/current $J                    # → 404 (لسه مااتعملش)
curl -s -X POST $B/meetings $J -d "{\"name\":\"x\",\"hymns\":[3,15,1],\"uid\":\"$U\",\"host_token\":\"$T\",\"current\":2}"
                                                     # → 201 {code:"7K3F", host_token:"$T", current:2}
curl -s -X POST $B/meetings $J -d "{\"name\":\"x\",\"hymns\":[3,15,1],\"uid\":\"$U\",\"host_token\":\"$T\"}"
                                                     # → 200 نفس الكود (مش اجتماع جديد)
curl -s $B/meetings/$U/current $J                    # → {current:2, hymn_id:1, code:"7K3F"}
curl -s -X PUT $B/meetings/$U/current $J -H "X-Host-Token: $T" -d '{"current":0,"hymn_id":15}'
                                                     # → 200 current:1 (اتصحح من hymn_id)
```

---

## ب) ربط الاجتماعات بالحساب

### ليه
- حاليًا الاجتماعات على الموبايل بس. لو حد مسح التطبيق أو غيّر الموبايل، اجتماعاته بتضيع، وكمان ميقدرش يحرّك الترانيم في اجتماعاته القديمة، لأن التوكن كان على الموبايل القديم.
- الخطة: **السيرفر هو الأساس** للي عامل حساب. الموبايل بيحتفظ بالقريب بس، يعني الاجتماعات الجاية واللي عدّى عليها لحد ٣٠ يوم، والأقدم بيتجاب من السيرفر صفحة صفحة.
- اللي مش عامل حساب يفضل شغال على الموبايل زي دلوقتي.

### التغييرات المطلوبة

**١) صاحب الاجتماع**
```php
Schema::table('meetings', function (Blueprint $t) {
    $t->foreignId('user_id')->nullable()->after('id')->constrained()->nullOnDelete();
    $t->text('host_token_enc')->nullable();   // التوكن مشفّر علشان يرجع لصاحبه على موبايل تاني
});
```
- في `POST /meetings`: لو الطلب فيه `Authorization: Bearer` صالح، خزّن `user_id`، وخزّن التوكن **مشفّر** بـ `Crypt::encryptString`، **مش hash بس**، علشان يرجع لصاحبه.
- الـ endpoints دي تفضل من غير تسجيل دخول إجباري. استخدم `auth:sanctum` بشكل **اختياري**، يعني `auth('sanctum')->user()` جوه الـ controller، مش middleware.
- لو المستخدم مسجّل دخول وطلب يعدّل اجتماع هو صاحبه، اقبل التعديل حتى من غير `X-Host-Token`.

**٢) الاجتماعات اللي انضميت لها**
```php
Schema::create('meeting_user', function (Blueprint $t) {
    $t->foreignId('meeting_id')->constrained()->cascadeOnDelete();
    $t->foreignId('user_id')->constrained()->cascadeOnDelete();
    $t->timestamp('joined_at')->useCurrent();
    $t->primary(['meeting_id', 'user_id']);
});
```
- `POST /meetings/{key}/join` (auth): يسجّل إني انضميت. التطبيق بيبعته بعد السكان أو بعد الدخول بالكود. لو اتبعت مرتين مفيش مشكلة.

**٣) قائمة "اجتماعاتي"**
`GET /me/meetings?page=1` (auth): اجتماعاتي اللي عملتها واللي انضميت لها، **الأحدث تاريخًا الأول**، ٢٠ في الصفحة، بنفس شكل الـ pagination بتاع `/questions`.
```json
{ "data": [
    { "code": "7K3F", "uid": "k3x9…", "role": "host", "host_token": "Ab12…",
      "name": "…", "type": 0, "date": "2026-11-20", "time": "19:00", "place": "", "notes": "",
      "color": 0, "hymns": [12, 5, 880], "host_controls": true, "current": 1,
      "updated_at": "…" },
    { "code": "Q8MZ", "uid": "…", "role": "guest" }
  ],
  "meta": { "current_page": 1, "last_page": 3 } }
```
- `role`: `host` لو أنا صاحبه، و`guest` لو انضميت له.
- `host_token` يرجع **للـ host بس**، بعد فك التشفير.

**٤) مسح من القائمة**
`DELETE /me/meetings/{key}` (auth):
- `guest`: يشيله من قائمتي بس، يعني يمسح السطر من `meeting_user`.
- `host`: يمسح الاجتماع نفسه.

**٥) رفع الاجتماعات القديمة لما المستخدم يعمل حساب**
`POST /me/meetings/claim` (auth) بـ body:
```json
{ "meetings": [ { "key": "7K3F", "host_token": "Ab12…" }, { "key": "Q8MZ" } ] }
```
- اللي معاه توكن صح، والاجتماع مالوش صاحب، يبقى `user_id` = أنا.
- اللي من غير توكن يتسجل إني انضميت له.

**٦) تنظيف تلقائي**
```php
Schedule::call(function () {
    // اجتماعات مالهاش صاحب ولا حد منضم لها بحساب، وفات عليها ٦ شهور
    Meeting::whereNull('user_id')
        ->whereDoesntHave('members')
        ->where('date', '<', now()->subMonths(6))
        ->delete();
})->daily();
```

### ملخص الـ endpoints الجديدة
| Method | Path | Auth | الوظيفة |
|---|---|---|---|
| POST | `/meetings` | اختياري | زي ما هو، ولو فيه حساب يتسجل باسمه |
| POST | `/meetings/{key}/join` | لازم | يسجّل إني انضميت |
| GET | `/me/meetings?page=` | لازم | اجتماعاتي (host + guest) |
| DELETE | `/me/meetings/{key}` | لازم | مسح من قائمتي |
| POST | `/me/meetings/claim` | لازم | رفع الاجتماعات القديمة اللي على الموبايل |

### Checklist التحديث ٢
- [ ] (أ) عمود `uid` unique، و`POST` يقبل `uid` و`host_token` و`current`.
- [ ] (أ) `POST` بنفس الـ uid والتوكن يرجّع نفس الاجتماع (200)، وبتوكن غلط يرجّع 409.
- [ ] (أ) كل `{key}` يقبل الكود أو الـ uid.
- [ ] (أ) `GET /current` فيه `code`.
- [ ] (أ) `hymn_id` بيصحّح المكان بدل 422.
- [ ] (ب) `user_id` + `meeting_user` + الـ endpoints الخمسة.
- [ ] (ب) `host_token` بيرجع للـ host بس في `/me/meetings`.

> **ترتيب التنفيذ:** (أ) الأول لأنه بيصلّح الـ bug، والتطبيق جاهز له. أول ما يترفع، الاجتماعات اللي اتعملت من غير نت هتشتغل لوحدها.
> بعده (ب)، وأنا هربط التطبيق بيه بعد ما يخلص.
