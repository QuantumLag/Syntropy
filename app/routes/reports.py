from fastapi import APIRouter, HTTPException
from app.services.firebase_service import get_db
from app.services.ai_services import generate_strategic_brief
from app.services.matcher_service import get_strategic_matches

router = APIRouter(prefix="/reports", tags=["reports"])

@router.get("/{report_id}/briefing")
def get_report_briefing(report_id: str):
    """
    Strategic Briefing Layer:
    Fetches a report and available volunteers, then generates a strategic plan.
    """
    try:
        if report_id.startswith("demo-"):
            # Mock data for demo incidents to prevent 404 errors
            if "1" in report_id:
                cluster = "Health"
                gap = "Critical shortage of trauma care personnel."
            elif "2" in report_id:
                cluster = "WASH"
                gap = "No water-quality testing kits available on-site."
            else:
                cluster = "Protection"
                gap = "Elderly evacuees lack access to prescription medications."
            
            report_data = {
                "id": report_id,
                "un_cluster": cluster,
                "gap_analysis": gap,
                "status": "pending_review"
            }
        else:
            db = get_db()
            
            # 1. Fetch the report from Firestore
            doc_ref = db.collection("reports").document(report_id)
            doc = doc_ref.get()
            
            if not doc.exists:
                raise HTTPException(status_code=404, detail=f"Report {report_id} not found")
            
            report_data = doc.to_dict()

        db = get_db()
        # 2. Fetch Available Volunteers (legacy briefing context)
        volunteers_ref = db.collection("volunteers").where("status", "==", "available")
        volunteers_docs = volunteers_ref.stream()
        volunteers_list = [v.to_dict() for v in volunteers_docs]

        # 3. Generate the Strategic Brief using AI
        briefing = generate_strategic_brief(report_data, volunteers_list)

        # 4. Strategic match layer with proximity and deployment strategy
        strategic = get_strategic_matches(report_id, report_data)
        
        return {
            "report_id": report_id,
            "status": report_data.get("status"),
            "briefing": briefing,
            "volunteer_count": len(volunteers_list),
            "strategy_text": strategic["strategy_text"],
            "matched_volunteers": strategic["matched_volunteers"],
            "incident": strategic["incident"],
        }

    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))
