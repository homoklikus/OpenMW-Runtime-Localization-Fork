// Odniesienie dla godot/tests/test_moons.gd: MoonModel z apps/openmw/mwworld/weather.cpp (OpenMW 0.52, GPLv3)
// skopiowany dosłownie z minimalnymi zaślepkami; wartości Moons_* = godot/data/openmw_fallback_defaults.json.
// g++ -std=c++17 tools/moon_ref.cpp -o /tmp/moon_ref && /tmp/moon_ref > godot/tests/data/moon_ref.json
#include <cmath>
#include <algorithm>
#include <string>
#include <cstdio>
#include <limits>
#include <map>
namespace MWRender { struct MoonState { enum class Phase { Full, WaningGibbous, ThirdQuarter, WaningCrescent, New, WaxingCrescent, FirstQuarter, WaxingGibbous, Unspecified };
 float mRotationFromHorizon; float mRotationFromNorth; Phase mPhase; float mShadowBlend; float mMoonAlpha; }; }
std::map<std::string,float> FB;
namespace Fallback { struct Map { static float getFloat(const std::string& k){ return FB.at(k);} }; }
namespace MWWorld {
struct TimeStamp { float h; int d; float getHour() const {return h;} int getDay() const {return d;} };
namespace {
        // Sign-safe and finite-safe division.
        float safeDivide(float numerator, float divisor)
        {
            if (divisor != 0.0f)
                return numerator / divisor;

            float magnitude = numerator != 0.0f ? std::numeric_limits<float>::max() : 0.0f;
            return std::signbit(numerator) != std::signbit(divisor) ? -magnitude : magnitude;
        }
}
    class MoonModel
    {
    public:
        MoonModel(const std::string& name);
        MoonModel(float fadeInStart, float fadeInFinish, float fadeOutStart, float fadeOutFinish, float axisOffset,
            float speed, float dailyIncrement, float fadeStartAngle, float fadeEndAngle, float moonShadowEarlyFadeAngle,
            float sunriseHour, float sunsetHour);

        MWRender::MoonState calculateState(const TimeStamp& gameTime) const;

    private:
        struct CycleDay
        {
            float mRiseHour{};
            float mHandoverHour{};
        };

        // Time constant for Morrowind parity.
        static constexpr float sOneMinute = 0.0167f;

        static constexpr float sRiseHourEpsilon = 1e-4f;

        // The moon repeats itself over this cycle.
        static constexpr int sDaysPerPhase = 3;
        static constexpr int sPhasesPerCycle = 8;
        static constexpr int sDaysPerCycle = sDaysPerPhase * sPhasesPerCycle;

        // This arises from the start date of 16 Last Seed, 427 (with 17 increments).
        // TODO: Find an alternate formula that doesn't rely on this day being fixed.
        static constexpr int sStartIncrements = 17;

        float mFadeInStart;
        float mFadeInFinish;
        float mFadeOutStart;
        float mFadeOutFinish;
        float mAxisOffset;
        float mSpeed;
        float mDegreesPerHour;
        float mDailyIncrement;
        float mFadeStartAngle;
        float mFadeEndAngle;
        float mMoonShadowEarlyFadeAngle;
        float mSunriseHour;
        float mSunsetHour;

        CycleDay mCycle[sDaysPerCycle];

        static float hourOfDay(float hours);
        static int dayOfCycle(int gameDay);
        static MWRender::MoonState::Phase phase(int gameDay, bool postHandover);

        void calculateSettings();
        void buildCycle();

        float hoursUntilVisible() const;
        float hoursUntilInvisible() const;
        float riseHour(int gameDay) const;
        float handoverHour(float prevRiseHour, float nextRiseHour) const;
        float rotation(float hours) const;
        float angle(float gameHour, float riseHour) const;
        float shadowBlend(float angle) const;
        float hourlyAlpha(float gameHour) const;
        float earlyMoonShadowAlpha(float angle) const;
    };

    MoonModel::MoonModel(float fadeInStart, float fadeInFinish, float fadeOutStart, float fadeOutFinish,
        float axisOffset, float speed, float dailyIncrement, float fadeStartAngle, float fadeEndAngle,
        float moonShadowEarlyFadeAngle, float sunriseHour, float sunsetHour)
        : mFadeInStart(fadeInStart)
        , mFadeInFinish(fadeInFinish)
        , mFadeOutStart(fadeOutStart)
        , mFadeOutFinish(fadeOutFinish)
        , mAxisOffset(axisOffset)
        , mSpeed(speed)
        , mDailyIncrement(dailyIncrement)
        , mFadeStartAngle(fadeStartAngle)
        , mFadeEndAngle(fadeEndAngle)
        , mMoonShadowEarlyFadeAngle(moonShadowEarlyFadeAngle)
        , mSunriseHour(sunriseHour)
        , mSunsetHour(sunsetHour)
    {
        calculateSettings();
        buildCycle();
    }

    MoonModel::MoonModel(const std::string& name)
        : mFadeInStart(Fallback::Map::getFloat("Moons_" + name + "_Fade_In_Start"))
        , mFadeInFinish(Fallback::Map::getFloat("Moons_" + name + "_Fade_In_Finish"))
        , mFadeOutStart(Fallback::Map::getFloat("Moons_" + name + "_Fade_Out_Start"))
        , mFadeOutFinish(Fallback::Map::getFloat("Moons_" + name + "_Fade_Out_Finish"))
        , mAxisOffset(Fallback::Map::getFloat("Moons_" + name + "_Axis_Offset"))
        , mSpeed(Fallback::Map::getFloat("Moons_" + name + "_Speed"))
        , mDailyIncrement(Fallback::Map::getFloat("Moons_" + name + "_Daily_Increment"))
        , mFadeStartAngle(Fallback::Map::getFloat("Moons_" + name + "_Fade_Start_Angle"))
        , mFadeEndAngle(Fallback::Map::getFloat("Moons_" + name + "_Fade_End_Angle"))
        , mMoonShadowEarlyFadeAngle(Fallback::Map::getFloat("Moons_" + name + "_Moon_Shadow_Early_Fade_Angle"))
        , mSunriseHour(Fallback::Map::getFloat("Weather_Sunrise_Time"))
        , mSunsetHour(Fallback::Map::getFloat("Weather_Sunset_Time"))
    {
        calculateSettings();
        buildCycle();
    }

    void MoonModel::calculateSettings()
    {
        // Morrowind's moon speed is tied to day length. A shorter day means a faster sun and
        // (weirdly) a faster moon too. The reverse-engineered formula is
        // mSpeed * 180 degrees (a full hemisphere) / day length (vanilla is 12 hours).
        float dayLength = mSunsetHour - mSunriseHour;
        mDegreesPerHour = safeDivide(mSpeed * 180.0f, dayLength);

        // Morrowind appears to have a minimum speed to avoid situations where the moon can't
        // complete a full rotation in a single 24-hour period. The minimum is 1 rotation in 23 hours.
        // Also weirdly, the minimum only applies to moon speeds that aren't literally signed negative.
        if (!std::signbit(mDegreesPerHour))
            mDegreesPerHour = std::max(mDegreesPerHour, 180.0f / 23.0f);

        // Morrowind appears to reduce mDailyIncrement with mod 24.0f to avoid situations where
        // the moon would increment more than an entire rotation in a single day.
        mDailyIncrement = std::fmod(mDailyIncrement, 24.0f);
    }

    void MoonModel::buildCycle()
    {
        // The moon changes to the next day's rise hour when it's out of sight, so each day depends
        // on the previous. We calculate an extra cycle to make the cached cycle accurate.
        constexpr int firstDay = 1 - sDaysPerCycle;
        float currentRiseHour = riseHour(firstDay);

        for (int day = firstDay + 1; day <= sDaysPerCycle; ++day)
        {
            float nextRiseHour = riseHour(day);
            float handover = handoverHour(currentRiseHour, nextRiseHour);

            if (day >= 1)
                mCycle[dayOfCycle(day)] = { currentRiseHour, handover };

            if (handover < 24.0f)
                currentRiseHour = nextRiseHour;
        }
    }

    MWRender::MoonState MoonModel::calculateState(const TimeStamp& gameTime) const
    {
        const CycleDay& today = mCycle[dayOfCycle(gameTime.getDay())];
        bool postHandover = gameTime.getHour() >= today.mHandoverHour;
        float currentRiseHour = postHandover ? mCycle[dayOfCycle(gameTime.getDay() + 1)].mRiseHour : today.mRiseHour;
        float rotationFromHorizon = angle(gameTime.getHour(), currentRiseHour);

        return { rotationFromHorizon,
            mAxisOffset, // Reverse engineered from Morrowind's scene graph rotation matrices.
            phase(gameTime.getDay(), postHandover), shadowBlend(rotationFromHorizon),
            earlyMoonShadowAlpha(rotationFromHorizon) * hourlyAlpha(gameTime.getHour()) };
    }

    inline float MoonModel::hoursUntilVisible() const
    {
        return safeDivide(mFadeEndAngle - mMoonShadowEarlyFadeAngle, rotation(1.0f));
    }

    inline float MoonModel::hoursUntilInvisible() const
    {
        return safeDivide(180.0f - mFadeEndAngle + mMoonShadowEarlyFadeAngle, rotation(1.0f));
    }

    inline float MoonModel::hourOfDay(float hours)
    {
        float hour = std::fmod(hours, 24.0f);
        return hour < 0.0f ? hour + 24.0f : hour;
    }

    inline int MoonModel::dayOfCycle(int gameDay)
    {
        // Get the current day's placement in the cycle.
        int day = (gameDay - 1) % sDaysPerCycle;
        return day < 0 ? day + sDaysPerCycle : day;
    }

    float MoonModel::riseHour(int gameDay) const
    {
        if (mDailyIncrement == 0.0f)
            return 0.0f;

        // Skip enough increments that the rise hour maintains a 24-day cycle.
        float skippedIncrements = (sDaysPerCycle - std::abs(sDaysPerCycle / mDailyIncrement))
            * std::floor(static_cast<float>(gameDay + sStartIncrements - 1) / sDaysPerCycle);
        float riseHour = mDailyIncrement * (gameDay + sStartIncrements - 1 - skippedIncrements);

        // We need to wrap the moon's rise hour between about 0,24 or -24,0 depending on daily increment.
        riseHour = std::fmod(riseHour, 24.0f);
        if (mDailyIncrement < 0.0f && riseHour > sRiseHourEpsilon)
            riseHour -= 24.0f;

        if (mDailyIncrement >= 0.0f && riseHour <= sRiseHourEpsilon)
            riseHour += 24.0f;

        return riseHour;
    }

    float MoonModel::handoverHour(float prevRiseHour, float nextRiseHour) const
    {
        // The handover hour is the point where the moon's rise hour switches to the next day's.
        // This makes the moon "jump" from one position to another, so Morrowind waits
        // until the moon is invisible to make the transition.

        // Whether the time elapsed since the rise hour places the moon in an invisible hour range.
        auto isInvisibleHour = [&](float gameHour, float riseHour) {
            float travelled = hourOfDay(gameHour - riseHour);
            return travelled < hoursUntilVisible() || travelled >= hoursUntilInvisible() - sRiseHourEpsilon;
        };

        // Whether the moon is invisible by alpha or by fade angle at both the old and new positions.
        auto isInvisible = [&](float gameHour) {
            bool transparent = hourlyAlpha(gameHour) <= 0.0f;
            return (transparent || isInvisibleHour(gameHour, prevRiseHour))
                && (isInvisibleHour(gameHour, nextRiseHour) || (transparent && gameHour < mSunriseHour));
        };

        // Midnight is the earliest possible invisible time.
        if (isInvisible(0.0f))
            return 0.0f;

        // Get the moon fadeout point and both days' invisible times, then find the earliest.
        // Moon settings can lead to no invisible times, which means no handover.
        float daytimeFade = mFadeOutFinish - sOneMinute;
        float prevRiseInvisibleHour = hourOfDay(prevRiseHour + hoursUntilInvisible());
        float nextRiseInvisibleHour = hourOfDay(nextRiseHour + hoursUntilInvisible());

        float handover = 999.0f; // No handover
        if (daytimeFade >= 0.0f && isInvisible(daytimeFade))
            handover = daytimeFade;

        if (isInvisible(prevRiseInvisibleHour))
            handover = std::min(handover, prevRiseInvisibleHour);

        if (isInvisible(nextRiseInvisibleHour))
            handover = std::min(handover, nextRiseInvisibleHour);

        return handover;
    }

    inline float MoonModel::rotation(float hours) const
    {
        return mDegreesPerHour * hours;
    }

    inline float MoonModel::angle(float gameHour, float riseHour) const
    {
        // Morrowind's moons start travel on one side of the horizon (let's call it H-rise) and travel 180 degrees to
        // the opposite horizon (let's call it H-set). Upon reaching H-set, they reset to H-rise until the next moon
        // rise.

        // A rise hour past this game hour means the moon rose the day before.
        float travelled = gameHour - riseHour;
        if (travelled < 0.0f)
            travelled += 24.0f;

        // Absolute value to account for negative non-zero speed moons
        float rotationFromHorizon = rotation(travelled);
        return std::abs(rotationFromHorizon) < 180.0f ? rotationFromHorizon : 0.0f;
    }

    inline MWRender::MoonState::Phase MoonModel::phase(int gameDay, bool postHandover)
    {
        // Morrowind starts with a full moon on 16 Last Seed and then begins to wane 17 Last Seed, working on a 3 day
        // phase cycle.

        // The phase changes when the active rise hour changes.
        int phaseDay = postHandover ? gameDay + 1 : gameDay;

        return static_cast<MWRender::MoonState::Phase>((phaseDay / sDaysPerPhase) % sPhasesPerCycle);
    }

    inline float MoonModel::shadowBlend(float angle) const
    {
        // The Fade End Angle and Fade Start Angle describe a region where the moon transitions from a solid disk
        // that is roughly the color of the sky, to a textured surface.
        // Depending on the current angle, the following values describe the ratio between the textured moon
        // and the solid disk:
        // 1. From Fade End Angle 1 to Fade Start Angle 1 (during moon rise): 0..1
        // 2. From Fade Start Angle 1 to Fade Start Angle 2 (between moon rise and moon set): 1 (textured)
        // 3. From Fade Start Angle 2 to Fade End Angle 2 (during moon set): 1..0
        // 4. From Fade End Angle 2 to Fade End Angle 1 (between moon set and moon rise): 0 (solid disk)
        float fadeAngle = mFadeStartAngle - mFadeEndAngle;
        float fadeEndAngle2 = 180.0f - mFadeEndAngle;
        float fadeStartAngle2 = 180.0f - mFadeStartAngle;
        if ((angle >= mFadeEndAngle) && (angle < mFadeStartAngle))
            return (angle - mFadeEndAngle) / fadeAngle;
        else if ((angle >= mFadeStartAngle) && (angle < fadeStartAngle2))
            return 1.0f;
        else if ((angle >= fadeStartAngle2) && (angle < fadeEndAngle2))
            return (fadeEndAngle2 - angle) / fadeAngle;
        else
            return 0.0f;
    }

    inline float MoonModel::hourlyAlpha(float gameHour) const
    {
        // Morrowind culls the moon one minute before mFadeOutFinish, but only when the moon has
        // a transparent hour range. If #2 below is <= 0, the early minute is skipped.
        float adjustedFadeOutFinish = mFadeInStart > mFadeOutFinish ? mFadeOutFinish - sOneMinute : mFadeOutFinish;

        // The Fade Out Start / Finish and Fade In Start / Finish describe the hours at which the moon
        // appears and disappears.
        // Depending on the current hour, the following values describe how transparent the moon is.
        // 1. From Fade Out Start to Fade Out Finish: 1..0
        // 2. From Fade Out Finish to Fade In Start: 0 (transparent)
        // 3. From Fade In Start to Fade In Finish: 0..1
        // 4. From Fade In Finish to Fade Out Start: 1 (solid)
        if ((gameHour >= mFadeOutStart) && (gameHour < adjustedFadeOutFinish))
            return (adjustedFadeOutFinish - gameHour) / (adjustedFadeOutFinish - mFadeOutStart);
        else if ((gameHour >= adjustedFadeOutFinish) && (gameHour < mFadeInStart))
            return 0.0f;
        else if ((gameHour >= mFadeInStart) && (gameHour < mFadeInFinish))
            return (gameHour - mFadeInStart) / (mFadeInFinish - mFadeInStart);
        else
            return 1.0f;
    }

    inline float MoonModel::earlyMoonShadowAlpha(float angle) const
    {
        // A moon at the horizon has either not yet risen or has finished its arc.
        // A negative moonShadowEarlyFadeAngle1 keeps the horizon permanently lit.
        if (angle <= 0.0f && mFadeEndAngle >= mMoonShadowEarlyFadeAngle)
            return 0.0f;

        // The Moon Shadow Early Fade Angle describes an arc relative to Fade End Angle.
        // Depending on the current angle, the following values describe how transparent the moon is.
        // 1. From Moon Shadow Early Fade Angle 1 to Fade End Angle 1 (during moon rise): 0..1
        // 2. From Fade End Angle 1 to Fade End Angle 2 (between moon rise and moon set): 1 (solid)
        // 3. From Fade End Angle 2 to Moon Shadow Early Fade Angle 2 (during moon set): 1..0
        // 4. From Moon Shadow Early Fade Angle 2 to Moon Shadow Early Fade Angle 1: 0 (transparent)
        float moonShadowEarlyFadeAngle1 = mFadeEndAngle - mMoonShadowEarlyFadeAngle;
        float fadeEndAngle2 = 180.0f - mFadeEndAngle;
        float moonShadowEarlyFadeAngle2 = fadeEndAngle2 + mMoonShadowEarlyFadeAngle;
        if ((angle >= moonShadowEarlyFadeAngle1) && (angle < mFadeEndAngle))
            return (angle - moonShadowEarlyFadeAngle1) / mMoonShadowEarlyFadeAngle;
        else if ((angle >= mFadeEndAngle) && (angle < fadeEndAngle2))
            return 1.0f;
        else if ((angle >= fadeEndAngle2) && (angle < moonShadowEarlyFadeAngle2))
            return (moonShadowEarlyFadeAngle2 - angle) / mMoonShadowEarlyFadeAngle;
        else
            return 0.0f;
    }
}
int main(){
 const char* keys[][2]={
  {"Moons_Masser_Axis_Offset","35"},
  {"Moons_Masser_Daily_Increment","1"},
  {"Moons_Masser_Fade_End_Angle","40"},
  {"Moons_Masser_Fade_In_Finish","15"},
  {"Moons_Masser_Fade_In_Start","14"},
  {"Moons_Masser_Fade_Out_Finish","10"},
  {"Moons_Masser_Fade_Out_Start","7"},
  {"Moons_Masser_Fade_Start_Angle","50"},
  {"Moons_Masser_Moon_Shadow_Early_Fade_Angle","0.5"},
  {"Moons_Masser_Size","55"},
  {"Moons_Masser_Speed",".5"},
  {"Moons_Secunda_Axis_Offset","50"},
  {"Moons_Secunda_Daily_Increment","1.2"},
  {"Moons_Secunda_Fade_End_Angle","30"},
  {"Moons_Secunda_Fade_In_Finish","15"},
  {"Moons_Secunda_Fade_In_Start","14"},
  {"Moons_Secunda_Fade_Out_Finish","10"},
  {"Moons_Secunda_Fade_Out_Start","7"},
  {"Moons_Secunda_Fade_Start_Angle","50"},
  {"Moons_Secunda_Moon_Shadow_Early_Fade_Angle","0.5"},
  {"Moons_Secunda_Size","20"},
  {"Moons_Secunda_Speed",".6"},
  {"Weather_Sunrise_Time","6"},{"Weather_Sunset_Time","18"},
 };
 for (auto& k: keys) FB[k[0]] = std::stof(k[1]);
 MWWorld::MoonModel m("Masser"), s("Secunda");
 printf("[");
 bool first=true;
 for (int day=0; day<=50; day+=1) for (int q=0;q<48;q+=1) { float h=q*0.5f;
  MWWorld::TimeStamp t{h,day};
  auto a=m.calculateState(t); auto b=s.calculateState(t);
  printf("%s[%d,%.2f,%.5f,%d,%.5f,%.5f,%.5f,%d,%.5f,%.5f]", first?"":",\n", day,h,a.mRotationFromHorizon,(int)a.mPhase,a.mShadowBlend,a.mMoonAlpha,
   b.mRotationFromHorizon,(int)b.mPhase,b.mShadowBlend,b.mMoonAlpha); first=false; }
 printf("]\n");
}
